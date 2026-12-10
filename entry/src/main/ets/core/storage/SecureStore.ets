import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '../util/Logger';

const ERR_NOT_FOUND: number = 24000002;

export interface ISecureStore {
  readString(alias: string): string | null;

  saveString(alias: string, value: string): boolean;

  remove(alias: string): boolean;
}

export class SecureStore implements ISecureStore {
  private cache: Map<string, string> = new Map<string, string>();
  private knownMissing: Set<string> = new Set<string>();

  private static bytes(value: string): Uint8Array {
    return new util.TextEncoder().encodeInto(value);
  }

  private static text(value: Uint8Array): string {
    return util.TextDecoder.create('utf-8').decodeToString(value);
  }

  readString(alias: string): string | null {
    const hit: string | undefined = this.cache.get(alias);
    if (hit !== undefined) {
      return hit;
    }
    if (this.knownMissing.has(alias)) {
      return null;
    }
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, SecureStore.bytes(alias));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const found: Array<asset.AssetMap> = asset.querySync(query);
      if (found.length === 0) {
        this.knownMissing.add(alias);
        return null;
      }
      const secret = found[0].get(asset.Tag.SECRET) as Uint8Array;
      const value: string = SecureStore.text(secret);
      this.cache.set(alias, value);
      return value;
    } catch (error) {
      const err = error as BusinessError;
      if (err.code === ERR_NOT_FOUND) {
        this.knownMissing.add(alias);
      } else {
        Logger.warn(`SecureStore read deferred (${err.code}): ${err.message}`);
      }
      return null;
    }
  }

  saveString(alias: string, value: string): boolean {
    const attrs: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    attrs.set(asset.Tag.SECRET, SecureStore.bytes(value));
    attrs.set(asset.Tag.ALIAS, SecureStore.bytes(alias));
    attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
    attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
    try {
      asset.addSync(attrs);
      this.cache.set(alias, value);
      this.knownMissing.delete(alias);
      return true;
    } catch (error) {
      const err = error as BusinessError;
      Logger.error(`SecureStore save failed (${err.code}): ${err.message}`);
      return false;
    }
  }

  remove(alias: string): boolean {
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, SecureStore.bytes(alias));
    try {
      asset.removeSync(query);
    } catch (error) {
      const err = error as BusinessError;
      if (err.code !== ERR_NOT_FOUND) {
        Logger.error(`SecureStore remove failed (${err.code}): ${err.message}`);
        return false;
      }
    }
    this.cache.delete(alias);
    this.knownMissing.add(alias);
    return true;
  }
}

export class SecureKeys {
  static readonly AUTH_TOKEN: string = 'musicspot.authToken';
}
