import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0xB0B0;
const TAG: string = 'MusicSpot';

/** Thin hilog wrapper — keeps %{public}s formatting in one place. */
export class Logger {
  static debug(message: string): void {
    hilog.debug(DOMAIN, TAG, '%{public}s', message);
  }

  static info(message: string): void {
    hilog.info(DOMAIN, TAG, '%{public}s', message);
  }

  static warn(message: string): void {
    hilog.warn(DOMAIN, TAG, '%{public}s', message);
  }

  static error(message: string): void {
    hilog.error(DOMAIN, TAG, '%{public}s', message);
  }
}
