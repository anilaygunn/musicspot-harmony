import { Strings } from '../util/Strings';

export enum ApiErrorKind {
  InvalidUrl,
  Network,
  Http,
  Unauthorized,
  Decoding,
  Timeout,
  Unknown,
  /** Backend ContentFilterService 422 OBJECTIONABLE_CONTENT. */
  ObjectionableContent,
  PhotoTooLarge,
  UsernameTaken,
  RateLimited,
  NotFound,
  ServerDown,
  NoConnection,
  ValidationFailed
}

/** Network Kit transport error codes worth translating for the user. */
const NET_ERR_NO_HOST: number = 2300006;
const NET_ERR_CONNECT: number = 2300007;
const NET_ERR_TIMEOUT: number = 2300028;
const NET_ERR_RESOLVE: number = 2300003;

/**
 * Port of APIError.swift — including classify(), which keeps raw backend text
 * ("validation failed") out of the UI and maps every rejection onto a
 * purpose-written message.
 */
export class ApiError extends Error {
  kind: ApiErrorKind;
  statusCode?: number;
  /** Server message, only kept when it actually explains something. */
  serverMessage?: string;

  constructor(kind: ApiErrorKind, serverMessage?: string, statusCode?: number) {
    super(serverMessage ?? ApiErrorKind[kind]);
    this.kind = kind;
    this.serverMessage = serverMessage;
    this.statusCode = statusCode;
  }

  get description(): string {
    switch (this.kind) {
      case ApiErrorKind.InvalidUrl:
        return Strings.get($r('app.string.error_invalid_url'));
      case ApiErrorKind.Network:
        return this.serverMessage ?? Strings.get($r('app.string.error_no_connection'));
      case ApiErrorKind.Http:
        return this.serverMessage ?? Strings.get($r('app.string.error_server_error'));
      case ApiErrorKind.Unauthorized:
        return Strings.get($r('app.string.error_session_expired'));
      case ApiErrorKind.Decoding:
        return Strings.get($r('app.string.error_unknown'));
      case ApiErrorKind.Timeout:
        return Strings.get($r('app.string.error_timeout'));
      case ApiErrorKind.ObjectionableContent:
        return this.serverMessage ?? Strings.get($r('app.string.error_objectionable_content'));
      case ApiErrorKind.PhotoTooLarge:
        return Strings.get($r('app.string.error_photo_too_large'));
      case ApiErrorKind.UsernameTaken:
        return Strings.get($r('app.string.error_username_taken'));
      case ApiErrorKind.RateLimited:
        return Strings.get($r('app.string.error_rate_limited'));
      case ApiErrorKind.NotFound:
        return Strings.get($r('app.string.error_not_found'));
      case ApiErrorKind.ServerDown:
        return Strings.get($r('app.string.error_server_down'));
      case ApiErrorKind.NoConnection:
        return Strings.get($r('app.string.error_no_connection'));
      case ApiErrorKind.ValidationFailed:
        return this.serverMessage ?? Strings.get($r('app.string.error_validation_failed'));
      default:
        return Strings.get($r('app.string.error_unknown'));
    }
  }

  get isObjectionableContent(): boolean {
    return this.kind === ApiErrorKind.ObjectionableContent;
  }

  get isUsernameTaken(): boolean {
    return this.kind === ApiErrorKind.UsernameTaken;
  }

  /**
   * Maps a non-2xx response onto a specific case. Field names from the server's
   * validation payload win; message/code matching is the fallback so gateway
   * level rejections (413 with an HTML body) still classify.
   */
  static classify(status: number, code: string | undefined, message: string | undefined,
                  fields: string[]): ApiError {
    const lowerCode: string = (code ?? '').toLowerCase();
    const lowerMsg: string = (message ?? '').toLowerCase();
    const lowerFields: string[] = fields.map((f: string) => f.toLowerCase());

    const fieldHit = (terms: string[]): boolean =>
      lowerFields.some((f: string) => terms.some((t: string) => f.includes(t)));

    const photoTerms: string[] = ['avatar', 'image', 'photo', 'file'];

    if (status === 413) {
      // Request entity too large — the classic oversized-upload rejection.
      return new ApiError(ApiErrorKind.PhotoTooLarge, undefined, status);
    }

    if (status === 400 || status === 409 || status === 422) {
      const sizeTerms: string[] = ['large', 'size', 'kilobyte', 'megabyte', 'mb', 'big'];
      const photoInMsg: boolean = photoTerms.some((t: string) => lowerMsg.includes(t))
        && sizeTerms.some((t: string) => lowerMsg.includes(t));
      if (fieldHit(photoTerms) || photoInMsg || lowerCode.includes('too_large')) {
        return new ApiError(ApiErrorKind.PhotoTooLarge, undefined, status);
      }
      if (fieldHit(['username']) || lowerMsg.includes('username') || lowerCode.includes('username')) {
        return new ApiError(ApiErrorKind.UsernameTaken, undefined, status);
      }
      if (fieldHit(['email']) || lowerMsg.includes('email')) {
        return new ApiError(ApiErrorKind.ValidationFailed,
          Strings.get($r('app.string.error_invalid_email')), status);
      }
      // Never surface raw "validation failed" boilerplate.
      const generic: boolean = lowerMsg.length === 0
        || lowerMsg.includes('validation')
        || lowerMsg.includes('unprocessable')
        || lowerMsg.includes('bad request');
      return new ApiError(ApiErrorKind.ValidationFailed, generic ? undefined : message, status);
    }

    if (status === 404) {
      return new ApiError(ApiErrorKind.NotFound, undefined, status);
    }
    if (status === 429) {
      return new ApiError(ApiErrorKind.RateLimited, undefined, status);
    }
    if (status >= 500) {
      return new ApiError(ApiErrorKind.ServerDown, undefined, status);
    }
    return new ApiError(ApiErrorKind.Http, message, status);
  }

  /** Wraps a transport/BusinessError into the app's error type. */
  static fromTransport(code: number, message: string): ApiError {
    if (code === NET_ERR_TIMEOUT) {
      return new ApiError(ApiErrorKind.Timeout);
    }
    if (code === NET_ERR_NO_HOST || code === NET_ERR_CONNECT || code === NET_ERR_RESOLVE) {
      return new ApiError(ApiErrorKind.NoConnection);
    }
    return new ApiError(ApiErrorKind.Network, message);
  }

  /** Any thrown value → a displayable ApiError. */
  static from(error: Object): ApiError {
    if (error instanceof ApiError) {
      return error;
    }
    if (error instanceof Error) {
      return new ApiError(ApiErrorKind.Unknown, error.message);
    }
    return new ApiError(ApiErrorKind.Unknown);
  }

  /** Message to show for any thrown value — the `catch` one-liner from iOS. */
  static describe(error: Object): string {
    return ApiError.from(error).description;
  }
}
