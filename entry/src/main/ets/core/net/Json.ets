import { Envelope } from '../../model/Dto';
import { Logger } from '../util/Logger';
import { ApiError, ApiErrorKind } from './ApiError';

/**
 * Every MusicSpot response is wrapped in { "data": …, "meta": … }.
 * This is APIClient.unwrap/decode from the iOS build: a parse failure becomes
 * a decoding ApiError instead of leaking a raw SyntaxError into a ViewModel.
 */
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
