import { Strings } from './Strings';

/**
 * Date helpers mirroring the iOS build:
 *  - ISO8601 parsing with and without fractional seconds (the backend sends both)
 *  - Date.timeAgo ("Just now", "5m ago", "3h ago", "2d ago")
 */
export class DateUtil {
  /** Parses an ISO8601 timestamp; returns `fallback` when the value is unusable. */
  static parseIso(value: string | undefined | null, fallback: number = Date.now()): number {
    if (value === undefined || value === null || value.length === 0) {
      return fallback;
    }
    const ms: number = Date.parse(value);
    if (!isNaN(ms)) {
      return ms;
    }
    // Date.parse rejects some fractional-second forms; strip them and retry.
    const stripped: string = value.replace(/\.\d+/, '');
    const retry: number = Date.parse(stripped);
    return isNaN(retry) ? fallback : retry;
  }

  static toIso(ms: number): string {
    return new Date(ms).toISOString();
  }

  /** Same thresholds and wording as Date+Extensions.swift. */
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
