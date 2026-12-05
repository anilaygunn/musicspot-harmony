import { image } from '@kit.ImageKit';

/** The upload bytes plus the scaled copy the UI should preview. */
export interface ProcessedImage {
  jpeg: ArrayBuffer;
  preview: image.PixelMap;
}

export interface IImageProcessor {
  /** 512 px avatar pipeline — every avatar upload goes through this. */
  avatar(source: image.PixelMap): Promise<ProcessedImage>;

  /** 1080 px drop photo, quality 0.75 — keeps uploads near 500 KB. */
  dropPhoto(source: image.PixelMap): Promise<ProcessedImage>;
}

/**
 * Raw camera-roll photos routinely exceed the server's upload limit and bounced
 * onboarding with a validation error, so nothing is uploaded unscaled.
 */
export class ImageProcessor implements IImageProcessor {
  avatar(source: image.PixelMap): Promise<ProcessedImage> {
    return ImageProcessor.scaleAndPack(source, 512, 80);
  }

  dropPhoto(source: image.PixelMap): Promise<ProcessedImage> {
    return ImageProcessor.scaleAndPack(source, 1080, 75);
  }

  private static async scaleAndPack(source: image.PixelMap, maxDimension: number,
                                    quality: number): Promise<ProcessedImage> {
    try {
      const info: image.ImageInfo = await source.getImageInfo();
      const ratio: number = Math.min(maxDimension / info.size.width,
        maxDimension / info.size.height, 1);
      // createScaledPixelMap returns a copy; scale() would mutate the image the
      // picker just handed us.
      const scaled: image.PixelMap = ratio < 1
        ? await source.createScaledPixelMap(ratio, ratio)
        : source;
      const result: ProcessedImage = {
        jpeg: await ImageProcessor.pack(scaled, quality),
        preview: scaled
      };
      return result;
    } catch (err) {
      // The callers only log this, so carry the cause in the message.
      throw new Error(`image processing failed: ${err}`);
    }
  }

  private static async pack(source: image.PixelMap, quality: number): Promise<ArrayBuffer> {
    const packer: image.ImagePacker = image.createImagePacker();
    const option: image.PackingOption = { format: 'image/jpeg', quality: quality };
    try {
      return await packer.packToData(source, option);
    } catch (err) {
      // scaleAndPack reports this; the catch is here so the packer is still
      // released and the throw is acknowledged where it happens.
      throw err as Error;
    } finally {
      await packer.release();
    }
  }
}
