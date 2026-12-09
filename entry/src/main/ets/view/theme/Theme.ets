import { font, UIContext } from '@kit.ArkUI';
import { Logger } from '../../core/util/Logger';

/**
 * MusicSpot design tokens — the "paper & ink" theme.
 * Light-first: white paper, near-black ink, soft gray-blue fills.
 *
 * iOS built each colour with a UIColor(traits:) closure. HarmonyOS resolves
 * light and dark from the resource qualifier instead, so the values live in
 * resources/base/element/color.json and resources/dark/element/color.json and
 * this file only names them. Changing a colour means editing the JSON, and
 * dark mode follows for free.
 */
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
  /** Already carries its alpha — the theme is flat, "glow" is a quiet shadow. */
  static readonly accentGlow: Resource = $r('app.color.accent_glow');

  /** Presence only: map pins, online dots, "Live now". Never decoration. */
  static readonly live: Resource = $r('app.color.live');
  static readonly liveGlow: Resource = $r('app.color.live_glow');

  static readonly danger: Resource = $r('app.color.danger');
  static readonly success: Resource = $r('app.color.success');
  static readonly warning: Resource = $r('app.color.warning');
  static readonly overlay: Resource = $r('app.color.overlay');
}

export const SORA: string = 'Sora';
const SORA_FILE: string = 'fonts/Sora-Variable.ttf';
/** Generic family ArkUI always resolves, whatever the device ships. */
const FALLBACK_FAMILY: string = 'sans-serif';
/**
 * Kill switch for the bundled face. Set it to false if titles still render
 * wrong on a device: every style then uses the system font and nothing else
 * about the layout changes.
 */
const USE_DISPLAY_FACE: boolean = true;

/**
 * The bundled display face.
 *
 * iOS could rely on Font.custom falling back to the system face when the font
 * failed to load. ArkUI will happily draw with a family it cannot resolve, and
 * the result is a screenful of boxes, so registration is verified here and the
 * family is only handed out once the font really answers to its name.
 */
export class Fonts {
  private static displayReady: boolean = false;

  /** Called once, from the root page, before anything is drawn. */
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
      // The registry is the only honest answer about whether it took, and it
      // has to be asked through the same UIContext the font went into.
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

/**
 * One typographic step: a size, a weight, and which face it belongs to.
 *
 * This used to be an AttributeModifier, with one shared instance per style.
 * ArkUI binds a modifier to a component node, so sharing a single instance
 * across many Texts is unsupported — the styles are plain data now and the
 * call sites chain fontSize / fontWeight / fontFamily themselves.
 */
export class TextStyle {
  readonly size: number;
  readonly weight: FontWeight;
  private readonly useDisplayFace: boolean;

  constructor(size: number, weight: FontWeight, useDisplayFace: boolean = false) {
    this.size = size;
    this.weight = weight;
    this.useDisplayFace = useDisplayFace;
  }

  /** Resolved per render, so a failed registration cannot reach the screen. */
  get family(): string {
    return this.useDisplayFace ? Fonts.displayFamily() : FALLBACK_FAMILY;
  }
}

export class BSText {
  // Display faces: Sora.
  static readonly display: TextStyle = new TextStyle(40, FontWeight.Bold, true);
  static readonly title1: TextStyle = new TextStyle(30, FontWeight.Bold, true);
  static readonly title2: TextStyle = new TextStyle(24, FontWeight.Medium, true);
  static readonly title3: TextStyle = new TextStyle(19, FontWeight.Medium, true);

  // UI and body text stays on the system face.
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

/** Control heights the layouts repeat. */
export class BSMetric {
  static readonly BUTTON_HEIGHT: number = 52;
  static readonly FIELD_HEIGHT: number = 52;
  static readonly OTP_BOX_WIDTH: number = 48;
  static readonly OTP_BOX_HEIGHT: number = 56;
}
