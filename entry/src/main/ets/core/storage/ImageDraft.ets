import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { AppEnv } from '../util/AppEnv';
import { Logger } from '../util/Logger';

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
