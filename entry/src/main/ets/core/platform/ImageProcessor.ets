import { image } from '@kit.ImageKit';

export interface ProcessedImage {
  jpeg: ArrayBuffer;
  preview: image.PixelMap;
}

export interface IImageProcessor {
  avatar(source: image.PixelMap): Promise<ProcessedImage>;

  dropPhoto(source: image.PixelMap): Promise<ProcessedImage>;
}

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
      const scaled: image.PixelMap = ratio < 1
        ? await source.createScaledPixelMap(ratio, ratio)
        : source;
      const result: ProcessedImage = {
        jpeg: await ImageProcessor.pack(scaled, quality),
        preview: scaled
      };
      return result;
    } catch (err) {
      throw new Error(`image processing failed: ${err}`);
    }
  }

  private static async pack(source: image.PixelMap, quality: number): Promise<ArrayBuffer> {
    const packer: image.ImagePacker = image.createImagePacker();
    const option: image.PackingOption = { format: 'image/jpeg', quality: quality };
    try {
      return await packer.packToData(source, option);
    } catch (err) {
      throw err as Error;
    } finally {
      await packer.release();
    }
  }
}
