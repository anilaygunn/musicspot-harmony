import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { ApiConfig } from './Endpoints';
import { ApiError, ApiErrorKind } from './ApiError';
import { ErrorBody } from '../../model/Dto';
import { ISecureStore, SecureKeys } from '../storage/SecureStore';
import { AppEvent, EventBus } from '../events/EventBus';
import { Logger } from '../util/Logger';
import { Strings } from '../util/Strings';

/** One field of a multipart/form-data body. */
export interface FormPart {
  name: string;
  /** Text field value. */
  value?: string;
  /** In-memory binary (JPEG bytes from the photo editor). */
  data?: ArrayBuffer;
  /** On-disk binary, used when the picker already handed us a file. */
  filePath?: string;
  fileName?: string;
  contentType?: string;
}

export interface IHttpClient {
  /** JSON request → raw response body. Throws ApiError on any non-2xx. */
  send(path: string, method: http.RequestMethod, jsonBody?: Object): Promise<string>;

  /** multipart/form-data request → raw response body. */
  upload(path: string, method: http.RequestMethod, parts: FormPart[]): Promise<string>;

  /**
   * Fire-and-forget call with an explicit bearer, for the one case where the
   * local session is already wiped (push-token unbind on sign-out).
   */
  sendWithBearer(path: string, method: http.RequestMethod, bearer: string, jsonBody?: Object): Promise<void>;
}

/**
 * Port of APIClient.swift's transport half.
 *
 * Network Kit's http module is used per request and destroyed afterwards
 * (recommended by the Huawei docs); responses are never served from cache, the
 * iOS build had the same rule after a cached GET /me kept resurrecting stale
 * profile data.
 */
export class HttpClient implements IHttpClient {
  private secure: ISecureStore;

  constructor(secure: ISecureStore) {
    this.secure = secure;
  }

  async send(path: string, method: http.RequestMethod = http.RequestMethod.GET,
             jsonBody?: Object): Promise<string> {
    const header: Record<string, string> = { 'Content-Type': 'application/json' };
    this.authorize(header);
    const options: http.HttpRequestOptions = {
      method: method,
      header: header,
      expectDataType: http.HttpDataType.STRING,
      usingCache: false,
      connectTimeout: ApiConfig.TIMEOUT_MS,
      readTimeout: ApiConfig.TIMEOUT_MS
    };
    if (jsonBody !== undefined) {
      options.extraData = JSON.stringify(jsonBody);
    }
    return this.perform(path, options);
  }

  async upload(path: string, method: http.RequestMethod, parts: FormPart[]): Promise<string> {
    const header: Record<string, string> = { 'Content-Type': 'multipart/form-data' };
    this.authorize(header);
    const options: http.HttpRequestOptions = {
      method: method,
      header: header,
      expectDataType: http.HttpDataType.STRING,
      usingCache: false,
      connectTimeout: ApiConfig.UPLOAD_TIMEOUT_MS,
      readTimeout: ApiConfig.UPLOAD_TIMEOUT_MS,
      multiFormDataList: parts.map((part: FormPart) => HttpClient.toMultiForm(part))
    };
    return this.perform(path, options);
  }

  async sendWithBearer(path: string, method: http.RequestMethod, bearer: string,
                       jsonBody?: Object): Promise<void> {
    const request = http.createHttp();
    try {
      const options: http.HttpRequestOptions = {
        method: method,
        header: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${bearer}`
        } as Record<string, string>,
        expectDataType: http.HttpDataType.STRING,
        usingCache: false,
        connectTimeout: 15_000,
        readTimeout: 15_000
      };
      if (jsonBody !== undefined) {
        options.extraData = JSON.stringify(jsonBody);
      }
      await request.request(ApiConfig.BASE_URL + path, options);
    } catch (err) {
      // Best effort by design: a backend without this route must not block sign-out.
      Logger.warn(`sendWithBearer ignored failure: ${err}`);
    } finally {
      request.destroy();
    }
  }

  // MARK: - Internals

  private authorize(header: Record<string, string>): void {
    const token: string | null = this.secure.readString(SecureKeys.AUTH_TOKEN);
    if (token !== null && token.length > 0) {
      header['Authorization'] = `Bearer ${token}`;
    }
  }

  private static toMultiForm(part: FormPart): http.MultiFormData {
    const form: http.MultiFormData = {
      name: part.name,
      contentType: part.contentType ?? 'text/plain'
    };
    if (part.value !== undefined) {
      form.data = part.value;
    }
    if (part.data !== undefined) {
      form.data = part.data;
    }
    if (part.filePath !== undefined) {
      form.filePath = part.filePath;
    }
    if (part.fileName !== undefined) {
      form.remoteFileName = part.fileName;
    }
    return form;
  }

  private async perform(path: string, options: http.HttpRequestOptions): Promise<string> {
    const request = http.createHttp();
    try {
      const response: http.HttpResponse = await request.request(ApiConfig.BASE_URL + path, options);
      const body: string = typeof response.result === 'string'
        ? response.result as string
        : JSON.stringify(response.result);
      this.checkStatus(response.responseCode as number, body);
      return body;
    } catch (error) {
      if (error instanceof ApiError) {
        throw error;
      }
      const err = error as BusinessError;
      throw ApiError.fromTransport(err.code, err.message);
    } finally {
      request.destroy();
    }
  }

  /**
   * Centralised status checker — 401 session expiry, 403 ACCOUNT_DISABLED,
   * 422 OBJECTIONABLE_CONTENT and everything else, exactly as on iOS.
   */
  private checkStatus(status: number, body: string): void {
    if (status >= 200 && status <= 299) {
      return;
    }

    if (status === 401) {
      this.endSession();
      throw new ApiError(ApiErrorKind.Unauthorized, undefined, status);
    }

    let parsed: ErrorBody | null = null;
    try {
      parsed = JSON.parse(body) as ErrorBody;
    } catch (err) {
      // Gateway-level rejections answer with HTML; classify() handles those by status.
      parsed = null;
    }

    if (status === 403 && parsed?.code === 'ACCOUNT_DISABLED') {
      this.endSession();
      throw new ApiError(ApiErrorKind.Unauthorized, undefined, status);
    }

    if (status === 422 && parsed?.code === 'OBJECTIONABLE_CONTENT') {
      const message: string = parsed?.message ?? Strings.get($r('app.string.error_objectionable_content'));
      throw new ApiError(ApiErrorKind.ObjectionableContent, message, status);
    }

    const fields: string[] = parsed?.errors !== undefined ? Object.keys(parsed.errors) : [];
    throw ApiError.classify(status, parsed?.code, parsed?.message, fields);
  }

  private endSession(): void {
    this.secure.remove(SecureKeys.AUTH_TOKEN);
    EventBus.emit(AppEvent.DidUnauthorize);
  }
}
