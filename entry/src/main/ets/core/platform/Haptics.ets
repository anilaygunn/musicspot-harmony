import { vibrator } from '@kit.SensorServiceKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '../util/Logger';

export interface IHaptics {
  /** UIImpactFeedbackGenerator(style: .light) — like, send, comment. */
  light(): void;

  /** UINotificationFeedbackGenerator .success — a drop was created. */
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
      // No vibrator, or the user disabled haptics — never worth surfacing.
      Logger.debug(`vibration skipped (${error.code})`);
    });
  }
}
