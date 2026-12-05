import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { cameraPicker } from '@kit.CameraKit';
import { camera } from '@kit.CameraKit';
import { AppEnv } from '../util/AppEnv';
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { Logger } from '../util/Logger';

export interface IPhotoPicker {
  /** Opens the system gallery picker. null when the user backs out. */
  pickImage(): Promise<image.PixelMap | null>;

  /** Opens the system camera. null when the user backs out. */
  takePhoto(): Promise<image.PixelMap | null>;
}

/**
 * PhotosPicker's counterpart. The system picker runs out of process and hands
 * back a URI the app may read, so no gallery permission is needed — the user
 * granting a specific photo IS the permission.
 */
export class PhotoPicker implements IPhotoPicker {
  async pickImage(): Promise<image.PixelMap | null> {
    try {
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
      if (result.photoUris.length === 0) {
        return null;
      }
      return await PhotoPicker.decode(result.photoUris[0]);
    } catch (err) {
      // Cancelling the picker throws too; nothing here is worth an error banner.
      Logger.warn(`photo pick ended without an image: ${err}`);
      return null;
    }
  }

  /**
   * The system camera, also out of process: it hands back a URI the app may
   * read, so no camera permission of our own is involved.
   */
  async takePhoto(): Promise<image.PixelMap | null> {
    try {
      const profile: cameraPicker.PickerProfile = {
        cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK
      };
      const result: cameraPicker.PickerResult = await cameraPicker.pick(AppEnv.context,
        [cameraPicker.PickerMediaType.PHOTO], profile);
      if (result.resultCode !== 0 || result.resultUri.length === 0) {
        return null;
      }
      return await PhotoPicker.decode(result.resultUri);
    } catch (err) {
      Logger.warn(`camera ended without a photo: ${err}`);
      return null;
    }
  }

  /** The URI is only readable while the fd is open, hence decode-then-close. */
  private static async decode(uri: string): Promise<image.PixelMap | null> {
    let file: fileIo.File | null = null;
    try {
      file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      const source: image.ImageSource = image.createImageSource(file.fd);
      return await source.createPixelMap();
    } catch (err) {
      Logger.warn(`could not decode the picked photo: ${err}`);
      return null;
    } finally {
      // A throwing close would otherwise mask the decoded result.
      try {
        if (file !== null) {
          fileIo.closeSync(file);
        }
      } catch (closeErr) {
        Logger.warn(`could not close the picked photo: ${closeErr}`);
      }
    }
  }
}
