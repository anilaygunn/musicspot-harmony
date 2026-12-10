import { Envelope } from '../../model/Dto';
import { Logger } from '../util/Logger';
import { ApiError, ApiErrorKind } from './ApiError';

export class Json {
  static envelope<T>(body: string): Envelope<T> {
    try {
      return JSON.parse(body) as Envelope<T>;
    } catch (err) {
      Logger.error(`response decode failed: ${err}`);
      throw new ApiError(ApiErrorKind.Decoding);
    }
  }

  static unwrap<T>(body: string): T {
    const data: T = Json.envelope<T>(body).data;
    if (data === undefined || data === null) {
      Logger.error('response had no data field');
      throw new ApiError(ApiErrorKind.Decoding);
    }
    return data;
  }
}
