import { AppEnv } from './AppEnv';
import { Logger } from './Logger';

export class Strings {
  static get(res: Resource): string {
    try {
      return AppEnv.context.resourceManager.getStringSync(res.id);
    } catch (err) {
      Logger.warn(`Strings.get failed: ${err}`);
      return '';
    }
  }

  static format(res: Resource, ...args: (string | number)[]): string {
    try {
      return AppEnv.context.resourceManager.getStringSync(res.id, ...args);
    } catch (err) {
      Logger.warn(`Strings.format failed: ${err}`);
      return Strings.get(res);
    }
  }
}
