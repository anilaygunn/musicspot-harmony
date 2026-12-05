import { preferences } from '@kit.ArkData';
import { AppEnv } from '../util/AppEnv';
import { Logger } from '../util/Logger';

export interface IKeyValueStore {
  getString(key: string, fallback: string): string;

  getBool(key: string, fallback: boolean): boolean;

  getNumber(key: string, fallback: number): number;

  getStringArray(key: string): string[];

  put(key: string, value: string | boolean | number): void;

  putStringArray(key: string, value: string[]): void;

  has(key: string): boolean;

  remove(key: string): void;
}

/**
 * UserDefaults counterpart (ArkData preferences): onboarding drafts, blocked-user
 * cache, music-taste cache, message-request decisions, consent flags.
 *
 * Values are written through synchronously and flushed in the background, so a
 * kill right after a write cannot lose the draft.
 */
export class KeyValueStore implements IKeyValueStore {
  private store: preferences.Preferences;

  constructor(name: string = 'bopspot') {
    this.store = preferences.getPreferencesSync(AppEnv.context, { name: name });
  }

  getString(key: string, fallback: string = ''): string {
    return this.read(key, fallback) as string;
  }

  getBool(key: string, fallback: boolean = false): boolean {
    return this.read(key, fallback) as boolean;
  }

  getNumber(key: string, fallback: number = 0): number {
    return this.read(key, fallback) as number;
  }

  /** getSync throws on a corrupt store; the fallback keeps callers simple. */
  private read(key: string, fallback: preferences.ValueType): preferences.ValueType {
    try {
      return this.store.getSync(key, fallback);
    } catch (err) {
      Logger.warn(`KeyValueStore read failed for ${key}: ${err}`);
      return fallback;
    }
  }

  getStringArray(key: string): string[] {
    const raw: string = this.getString(key, '');
    if (raw.length === 0) {
      return [];
    }
    try {
      return JSON.parse(raw) as string[];
    } catch (err) {
      Logger.warn(`KeyValueStore array parse failed for ${key}: ${err}`);
      return [];
    }
  }

  put(key: string, value: string | boolean | number): void {
    try {
      this.store.putSync(key, value);
    } catch (err) {
      Logger.error(`KeyValueStore write failed for ${key}: ${err}`);
      return;
    }
    this.flush();
  }

  putStringArray(key: string, value: string[]): void {
    this.put(key, JSON.stringify(value));
  }

  has(key: string): boolean {
    try {
      return this.store.hasSync(key);
    } catch (err) {
      Logger.warn(`KeyValueStore has failed for ${key}: ${err}`);
      return false;
    }
  }

  remove(key: string): void {
    try {
      this.store.deleteSync(key);
    } catch (err) {
      Logger.error(`KeyValueStore delete failed for ${key}: ${err}`);
      return;
    }
    this.flush();
  }

  private flush(): void {
    this.store.flush().catch((err: Error) => {
      Logger.warn(`KeyValueStore flush failed: ${err.message}`);
    });
  }
}

/** Every persisted key in one place (iOS used bare string literals). */
export class StoreKeys {
  static readonly HAS_LAUNCHED_BEFORE: string = 'hasLaunchedBefore';
  static readonly LAST_DEVICE_TOKEN: string = 'lastDeviceToken';
  static readonly HAS_SHOWN_CHECKIN_CONSENT: string = 'hasShownCheckInConsent';
  static readonly ACCEPTED_MESSAGE_REQUESTS: string = 'acceptedMessageRequests';
  static readonly DECLINED_MESSAGE_REQUESTS: string = 'declinedMessageRequests';

  static readonly OB_STEP: string = 'bopspot.onboarding.step';
  static readonly OB_NAME: string = 'bopspot.onboarding.displayName';
  static readonly OB_USERNAME: string = 'bopspot.onboarding.username';
  static readonly OB_BIO: string = 'bopspot.onboarding.bio';
  static readonly OB_ARTISTS: string = 'bopspot.onboarding.artists';
  static readonly OB_SONGS: string = 'bopspot.onboarding.songs';

  static blockedUsers(userId: string): string {
    return `blockedUsers_${userId}`;
  }

  static musicTastes(userId: string): string {
    return `musicTastes_${userId}`;
  }
}
