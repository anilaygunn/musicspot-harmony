import { font, UIContext } from '@kit.ArkUI';
import { Logger } from '../../core/util/Logger';

export class BSColor {
  static readonly bgPrimary: Resource = $r('app.color.bg_primary');
  static readonly bgSecondary: Resource = $r('app.color.bg_secondary');
  static readonly surface: Resource = $r('app.color.surface');
  static readonly surfaceElevated: Resource = $r('app.color.surface_elevated');
  static readonly surfaceHigh: Resource = $r('app.color.surface_high');
  static readonly hairline: Resource = $r('app.color.hairline');

  static readonly textPrimary: Resource = $r('app.color.text_primary');
  static readonly textSecondary: Resource = $r('app.color.text_secondary');
  static readonly textTertiary: Resource = $r('app.color.text_tertiary');
  static readonly textInverse: Resource = $r('app.color.text_inverse');

  static readonly accent: Resource = $r('app.color.accent');
  static readonly accentPressed: Resource = $r('app.color.accent_pressed');
  static readonly accentSoft: Resource = $r('app.color.accent_soft');
  static readonly accentGlow: Resource = $r('app.color.accent_glow');

  static readonly live: Resource = $r('app.color.live');
  static readonly liveGlow: Resource = $r('app.color.live_glow');

  static readonly danger: Resource = $r('app.color.danger');
  static readonly success: Resource = $r('app.color.success');
  static readonly warning: Resource = $r('app.color.warning');
  static readonly overlay: Resource = $r('app.color.overlay');
}

export const SORA: string = 'Sora';
const SORA_FILE: string = 'fonts/Sora-Variable.ttf';
const FALLBACK_FAMILY: string = 'sans-serif';
const USE_DISPLAY_FACE: boolean = true;

export class Fonts {
  private static displayReady: boolean = false;

  static register(ui: UIContext): void {
    if (!USE_DISPLAY_FACE) {
      Logger.info('display face disabled; using the system font');
      return;
    }
    try {
      ui.getFont().registerFont({ familyName: SORA, familySrc: $rawfile(SORA_FILE) });
    } catch (err) {
      Logger.warn(`could not register ${SORA}: ${err}`);
      Fonts.displayReady = false;
      return;
    }
    try {
      const info: font.FontInfo = ui.getFont().getFontByName(SORA);
      Fonts.displayReady = info.family === SORA;
    } catch (err) {
      Logger.warn(`${SORA} did not register: ${err}`);
      Fonts.displayReady = false;
    }
    Logger.info(`display face: ${Fonts.displayReady ? SORA : 'system fallback'}`);
  }

  static displayFamily(): string {
    return USE_DISPLAY_FACE && Fonts.displayReady ? SORA : FALLBACK_FAMILY;
  }
}

export class TextStyle {
  readonly size: number;
  readonly weight: FontWeight;
  private readonly useDisplayFace: boolean;

  constructor(size: number, weight: FontWeight, useDisplayFace: boolean = false) {
    this.size = size;
    this.weight = weight;
    this.useDisplayFace = useDisplayFace;
  }

  get family(): string {
    return this.useDisplayFace ? Fonts.displayFamily() : FALLBACK_FAMILY;
  }
}

export class BSText {
  static readonly display: TextStyle = new TextStyle(40, FontWeight.Bold, true);
  static readonly title1: TextStyle = new TextStyle(30, FontWeight.Bold, true);
  static readonly title2: TextStyle = new TextStyle(24, FontWeight.Medium, true);
  static readonly title3: TextStyle = new TextStyle(19, FontWeight.Medium, true);

  static readonly headline: TextStyle = new TextStyle(17, FontWeight.Medium);
  static readonly body: TextStyle = new TextStyle(17, FontWeight.Normal);
  static readonly bodyEmph: TextStyle = new TextStyle(17, FontWeight.Medium);
  static readonly subhead: TextStyle = new TextStyle(15, FontWeight.Normal);
  static readonly caption: TextStyle = new TextStyle(13, FontWeight.Medium);
  static readonly micro: TextStyle = new TextStyle(11, FontWeight.Medium);
}

export class BSRadius {
  static readonly PILL: number = 999;
  static readonly SM: number = 10;
  static readonly MD: number = 16;
  static readonly LG: number = 22;
  static readonly SHEET: number = 28;
}

export class BSMetric {
  static readonly BUTTON_HEIGHT: number = 52;
  static readonly FIELD_HEIGHT: number = 52;
  static readonly OTP_BOX_WIDTH: number = 48;
  static readonly OTP_BOX_HEIGHT: number = 56;
}
