import { vibrator } from '@kit.SensorServiceKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '../util/Logger';

export interface IHaptics {
  light(): void;

  success(): void;
}

export class Haptics implements IHaptics {
  light(): void {
    Haptics.fire(20);
  }

  success(): void {
    Haptics.fire(40);
  }

  private static fire(durationMs: number): void {
    const effect: vibrator.VibrateTime = { type: 'time', duration: durationMs };
    const attribute: vibrator.VibrateAttribute = { usage: 'touch' };
    vibrator.startVibration(effect, attribute).catch((error: BusinessError) => {
      Logger.debug(`vibration skipped (${error.code})`);
    });
  }
}
