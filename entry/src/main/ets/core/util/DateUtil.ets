import { Strings } from './Strings';

export class DateUtil {
  static parseIso(value: string | undefined | null, fallback: number = Date.now()): number {
    if (value === undefined || value === null || value.length === 0) {
      return fallback;
    }
    const ms: number = Date.parse(value);
    if (!isNaN(ms)) {
      return ms;
    }
    const stripped: string = value.replace(/\.\d+/, '');
    const retry: number = Date.parse(stripped);
    return isNaN(retry) ? fallback : retry;
  }

  static toIso(ms: number): string {
    return new Date(ms).toISOString();
  }

  static timeAgo(ms: number): string {
    const seconds: number = (Date.now() - ms) / 1000;
    if (seconds < 60) {
      return Strings.get($r('app.string.common_just_now'));
    }
    if (seconds < 3600) {
      return `${Math.floor(seconds / 60)}m ago`;
    }
    if (seconds < 86400) {
      return `${Math.floor(seconds / 3600)}h ago`;
    }
    return `${Math.floor(seconds / 86400)}d ago`;
  }
}
