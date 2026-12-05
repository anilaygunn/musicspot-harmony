import { AppEnv } from './AppEnv';
import { Logger } from './Logger';

/**
 * Resource string access for the layers that cannot use $r() directly
 * (ViewModels, repositories, error mapping).
 *
 * The iOS build read the same copy through String(localized:); here the
 * en (base) and tr_TR element files carry it.
 */
export class Strings {
  static get(res: Resource): string {
    try {
      return AppEnv.context.resourceManager.getStringSync(res.id);
    } catch (err) {
      Logger.warn(`Strings.get failed: ${err}`);
      return '';
    }
  }

  /** %s / %d substitution, e.g. Strings.format($r('app.string.block_confirm'), name). */
  static format(res: Resource, ...args: (string | number)[]): string {
    try {
      return AppEnv.context.resourceManager.getStringSync(res.id, ...args);
    } catch (err) {
      Logger.warn(`Strings.format failed: ${err}`);
      return Strings.get(res);
    }
  }
}
