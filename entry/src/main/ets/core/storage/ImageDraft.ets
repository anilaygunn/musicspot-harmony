import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { AppEnv } from '../util/AppEnv';
import { Logger } from '../util/Logger';

/**
 * A single picked photo, parked in the cache directory so it survives a crash
 * along with the rest of the draft it belongs to.
 *
 * preferences is the wrong place for image bytes, and the onboarding avatar and
 * the drop photo need exactly the same three operations, so they share this.
 */
export class ImageDraft {
  private path: string;

  constructor(name: string) {
    this.path = `${AppEnv.context.cacheDir}/${name}`;
  }

  write(jpeg: ArrayBuffer): void {
    try {
      const file = fileIo.openSync(this.path,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, jpeg);
      } finally {
        fileIo.closeSync(file);
      }
    } catch (err) {
      Logger.warn(`image draft write failed (${this.path}): ${err}`);
    }
  }

  /** The bytes as stored, for re-uploading without re-encoding. */
  readBytes(): ArrayBuffer | null {
    try {
      if (!fileIo.accessSync(this.path)) {
        return null;
      }
      const size: number = fileIo.statSync(this.path).size;
      if (size === 0) {
        return null;
      }
      const buffer: ArrayBuffer = new ArrayBuffer(size);
      const file = fileIo.openSync(this.path, fileIo.OpenMode.READ_ONLY);
      try {
        fileIo.readSync(file.fd, buffer);
      } finally {
        fileIo.closeSync(file);
      }
      return buffer;
    } catch (err) {
      Logger.warn(`image draft read failed (${this.path}): ${err}`);
      return null;
    }
  }

  /** The same bytes decoded, for showing the preview again. */
  async readPreview(bytes: ArrayBuffer): Promise<image.PixelMap | null> {
    try {
      return await image.createImageSource(bytes).createPixelMap();
    } catch (err) {
      Logger.warn(`image draft decode failed (${this.path}): ${err}`);
      return null;
    }
  }

  clear(): void {
    try {
      if (fileIo.accessSync(this.path)) {
        fileIo.unlinkSync(this.path);
      }
    } catch (err) {
      Logger.warn(`image draft delete failed (${this.path}): ${err}`);
    }
  }
}
