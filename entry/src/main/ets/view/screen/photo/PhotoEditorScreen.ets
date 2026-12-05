import { effectKit } from '@kit.ArkGraphics2D';
import { image } from '@kit.ImageKit';
import { Logger } from '../../../core/util/Logger';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';

const MIN_ZOOM: number = 1;
const MAX_ZOOM: number = 4;
/** Luminance weights, the same ones Core Image uses. */
const LUM_R: number = 0.299;
const LUM_G: number = 0.587;
const LUM_B: number = 0.114;

export enum PhotoStyle {
  Original,
  Mono,
  Chrome,
  Fade,
  Instant
}

const STYLE_ORDER: PhotoStyle[] = [
  PhotoStyle.Original, PhotoStyle.Mono, PhotoStyle.Chrome, PhotoStyle.Fade, PhotoStyle.Instant
];

/**
 * 4x5 colour matrices, row-first, offsets in 0..1.
 *
 * Core Image's photo effects are proprietary tone curves; these are honest
 * approximations built from saturation, contrast and a tint, which is what
 * those presets amount to visually. Mono is exact — grayscale is unambiguous.
 */
class ColorMatrix {
  static identity(): number[] {
    return [
      1, 0, 0, 0, 0,
      0, 1, 0, 0, 0,
      0, 0, 1, 0, 0,
      0, 0, 0, 1, 0
    ];
  }

  /** Saturation, contrast and brightness in one matrix, as iOS colorControls. */
  static controls(saturation: number, contrast: number, brightness: number): number[] {
    const s: number = saturation;
    const sr: number = (1 - s) * LUM_R;
    const sg: number = (1 - s) * LUM_G;
    const sb: number = (1 - s) * LUM_B;
    // Contrast pivots around mid grey, then brightness shifts the result.
    const c: number = contrast;
    const o: number = (1 - c) * 0.5 + brightness;
    return [
      (sr + s) * c, sg * c, sb * c, 0, o,
      sr * c, (sg + s) * c, sb * c, 0, o,
      sr * c, sg * c, (sb + s) * c, 0, o,
      0, 0, 0, 1, 0
    ];
  }

  static tint(red: number, green: number, blue: number): number[] {
    return [
      1, 0, 0, 0, red,
      0, 1, 0, 0, green,
      0, 0, 1, 0, blue,
      0, 0, 0, 1, 0
    ];
  }

  /** `second` applied after `first`. */
  static compose(second: number[], first: number[]): number[] {
    const out: number[] = [];
    for (let row = 0; row < 4; row++) {
      for (let col = 0; col < 5; col++) {
        let sum: number = 0;
        for (let k = 0; k < 4; k++) {
          sum += second[row * 5 + k] * first[k * 5 + col];
        }
        if (col === 4) {
          sum += second[row * 5 + 4];
        }
        out.push(sum);
      }
    }
    return out;
  }

  static style(style: PhotoStyle): number[] {
    switch (style) {
      case PhotoStyle.Mono:
        return ColorMatrix.controls(0, 1.05, 0);
      case PhotoStyle.Chrome:
        return ColorMatrix.controls(1.4, 1.1, 0);
      case PhotoStyle.Fade:
        return ColorMatrix.compose(ColorMatrix.tint(0.05, 0.04, 0.04),
          ColorMatrix.controls(0.85, 0.85, 0));
      case PhotoStyle.Instant:
        return ColorMatrix.compose(ColorMatrix.tint(0.06, 0.01, -0.04),
          ColorMatrix.controls(0.75, 1.05, 0));
      default:
        return ColorMatrix.identity();
    }
  }

  static isIdentity(matrix: number[]): boolean {
    const id: number[] = ColorMatrix.identity();
    for (let i = 0; i < id.length; i++) {
      if (Math.abs(matrix[i] - id[i]) > 0.0001) {
        return false;
      }
    }
    return true;
  }
}

/**
 * Crop and tune a picked photo before it is uploaded: pinch and drag inside a
 * fixed frame, five preset styles, three sliders.
 *
 * Preview and export run the exact same 4x5 matrix — ArkUI's Image.colorFilter
 * and effectKit's setColorMatrix take the same format — so what you see is what
 * gets uploaded.
 */
@ComponentV2
export struct PhotoEditorScreen {
  @Require @Param source: image.PixelMap;
  /** Crop frame aspect, width / height. 1 for avatars. */
  @Param aspect: number = 1;
  @Event onDone: (edited: image.PixelMap) => void = () => {
  };
  @Event onCancel: () => void = () => {
  };

  @Local zoom: number = 1;
  @Local offsetX: number = 0;
  @Local offsetY: number = 0;
  // `brightness`, `contrast` and `saturate` are universal ArkUI attributes, so
  // a component field may not share those names.
  @Local adjBrightness: number = 0;
  @Local adjContrast: number = 1;
  @Local adjSaturation: number = 1;
  @Local style: PhotoStyle = PhotoStyle.Original;
  @Local showAdjust: boolean = false;
  @Local canvasWidth: number = 0;
  @Local canvasHeight: number = 0;
  @Local exporting: boolean = false;

  private zoomAtStart: number = 1;
  private offsetAtStartX: number = 0;
  private offsetAtStartY: number = 0;
  private sourceWidth: number = 1;
  private sourceHeight: number = 1;

  aboutToAppear(): void {
    try {
      const info: image.ImageInfo = this.source.getImageInfoSync();
      this.sourceWidth = info.size.width;
      this.sourceHeight = info.size.height;
    } catch (err) {
      Logger.warn(`could not read the photo's size: ${err}`);
    }
  }

  private matrix(): number[] {
    return ColorMatrix.compose(
      ColorMatrix.controls(this.adjSaturation, this.adjContrast, this.adjBrightness),
      ColorMatrix.style(this.style));
  }

  private frameWidth(): number {
    if (this.canvasWidth === 0 || this.canvasHeight === 0) {
      return 0;
    }
    return this.canvasWidth / this.canvasHeight > this.aspect
      ? this.canvasHeight * this.aspect
      : this.canvasWidth;
  }

  private frameHeight(): number {
    const width: number = this.frameWidth();
    return width === 0 ? 0 : width / this.aspect;
  }

  /** Keeps the crop frame fully covered by the photo. */
  private clamp(): void {
    const frameW: number = this.frameWidth();
    const frameH: number = this.frameHeight();
    if (frameW === 0) {
      return;
    }
    const fill: number = Math.max(frameW / this.sourceWidth, frameH / this.sourceHeight) * this.zoom;
    const maxX: number = Math.max(0, (this.sourceWidth * fill - frameW) / 2);
    const maxY: number = Math.max(0, (this.sourceHeight * fill - frameH) / 2);
    this.offsetX = Math.min(Math.max(this.offsetX, -maxX), maxX);
    this.offsetY = Math.min(Math.max(this.offsetY, -maxY), maxY);
  }

  /**
   * Crops to what the frame shows, then applies the matrix. The crop runs
   * first because a per-pixel matrix does not care about order and the filter
   * then has fewer pixels to touch.
   */
  private async exportImage(): Promise<void> {
    if (this.exporting) {
      return;
    }
    this.exporting = true;
    try {
      const frameW: number = this.frameWidth();
      const frameH: number = this.frameHeight();
      if (frameW > 0) {
        const fill: number = Math.max(frameW / this.sourceWidth, frameH / this.sourceHeight) * this.zoom;
        const visibleW: number = frameW / fill;
        const visibleH: number = frameH / fill;
        // Screen offsets are in frame points; divide by the fill scale to get pixels.
        const centerX: number = this.sourceWidth / 2 - this.offsetX / fill;
        const centerY: number = this.sourceHeight / 2 - this.offsetY / fill;
        const x: number = Math.max(0, Math.round(centerX - visibleW / 2));
        const y: number = Math.max(0, Math.round(centerY - visibleH / 2));
        const region: image.Region = {
          x: x,
          y: y,
          size: {
            width: Math.round(Math.min(visibleW, this.sourceWidth - x)),
            height: Math.round(Math.min(visibleH, this.sourceHeight - y))
          }
        };
        // cropSync works in place: the picked PixelMap exists for this edit.
        this.source.cropSync(region);
      }

      const matrix: number[] = this.matrix();
      if (ColorMatrix.isIdentity(matrix)) {
        this.onDone(this.source);
      } else {
        const filtered: image.PixelMap = await effectKit.createEffect(this.source)
          .setColorMatrix(matrix)
          .getEffectPixelMap();
        this.onDone(filtered);
      }
    } catch (err) {
      Logger.warn(`photo export failed, using the picked image: ${err}`);
      this.onDone(this.source);
    }
    this.exporting = false;
  }

  build() {
    Column() {
      Row() {
        Text($r('app.string.common_cancel'))
          .fontSize(BSText.body.size)
          .fontColor(BSColor.accent)
          .onClick(() => this.onCancel())
        Text($r('app.string.photo_edit_title'))
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        if (this.exporting) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color(BSColor.accent)
        } else {
          Text($r('app.string.common_done'))
            .fontSize(BSText.body.size)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.accent)
            .onClick(() => {
              this.exportImage();
            })
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 12 })

      // Crop canvas
      Stack({ alignContent: Alignment.Bottom }) {
        Stack() {
          if (this.frameWidth() > 0) {
            Image(this.source)
              .width(this.frameWidth())
              .height(this.frameHeight())
              .objectFit(ImageFit.Cover)
              .scale({ x: this.zoom, y: this.zoom })
              .translate({ x: this.offsetX, y: this.offsetY })
              .colorFilter(new ColorFilter(this.matrix()))
              .draggable(false)
          }
        }
        .width(this.frameWidth())
        .height(this.frameHeight())
        .clip(true)
        .borderRadius(BSRadius.MD)
        .borderWidth(1)
        .borderColor(BSColor.hairline)
        .gesture(
          GestureGroup(GestureMode.Parallel,
            PanGesture()
              .onActionUpdate((event: GestureEvent) => {
                this.offsetX = this.offsetAtStartX + event.offsetX;
                this.offsetY = this.offsetAtStartY + event.offsetY;
                this.clamp();
              })
              .onActionEnd(() => {
                this.offsetAtStartX = this.offsetX;
                this.offsetAtStartY = this.offsetY;
              }),
            PinchGesture()
              .onActionUpdate((event: GestureEvent) => {
                this.zoom = Math.min(Math.max(this.zoomAtStart * event.scale, MIN_ZOOM), MAX_ZOOM);
                this.clamp();
              })
              .onActionEnd(() => {
                this.zoomAtStart = this.zoom;
                this.offsetAtStartX = this.offsetX;
                this.offsetAtStartY = this.offsetY;
              })
          )
        )

        Text($r('app.string.photo_crop_hint'))
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.textTertiary)
          .margin({ bottom: 2 })
      }
      .layoutWeight(1)
      .width('100%')
      .padding(20)
      .onAreaChange((_oldValue: Area, newValue: Area) => {
        this.canvasWidth = newValue.width as number;
        this.canvasHeight = newValue.height as number;
      })

      this.controls()
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }

  @Builder
  controls() {
    Column({ space: 12 }) {
      Row() {
        this.tab($r('app.string.photo_styles'), false)
        this.tab($r('app.string.photo_adjust'), true)
      }
      .width('100%')
      .padding(2)
      .margin({ left: 20, right: 20 })
      .backgroundColor(BSColor.surface)
      .borderRadius(BSRadius.SM)

      if (!this.showAdjust) {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(STYLE_ORDER, (option: PhotoStyle) => {
              Text(PhotoEditorScreen.styleLabel(option))
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(this.style === option ? BSColor.textInverse : BSColor.textPrimary)
                .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                .backgroundColor(this.style === option ? BSColor.accent : BSColor.accentSoft)
                .borderRadius(BSRadius.PILL)
                .onClick(() => {
                  this.style = option;
                })
            }, (option: PhotoStyle) => `${option}`)
          }
          .padding({ left: 20, right: 20 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        .height(44)
        .align(Alignment.Start)
      } else {
        Column({ space: 8 }) {
          this.slider($r('app.string.photo_brightness'), this.adjBrightness, -0.25, 0.25,
            (value: number) => {
              this.adjBrightness = value;
            })
          this.slider($r('app.string.photo_contrast'), this.adjContrast, 0.8, 1.2,
            (value: number) => {
              this.adjContrast = value;
            })
          this.slider($r('app.string.photo_saturation'), this.adjSaturation, 0, 2,
            (value: number) => {
              this.adjSaturation = value;
            })
          Text($r('app.string.photo_reset'))
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.accent)
            .onClick(() => {
              this.adjBrightness = 0;
              this.adjContrast = 1;
              this.adjSaturation = 1;
            })
        }
        .width('100%')
        .padding({ left: 20, right: 20 })
      }
    }
    .width('100%')
    .padding({ top: 14, bottom: 14 })
  }

  @Builder
  tab(label: ResourceStr, adjust: boolean) {
    Text(label)
      .fontSize(14)
      .fontWeight(this.showAdjust === adjust ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.showAdjust === adjust ? BSColor.textPrimary : BSColor.textSecondary)
      .textAlign(TextAlign.Center)
      .layoutWeight(1)
      .height(34)
      .backgroundColor(this.showAdjust === adjust ? BSColor.surfaceElevated : Color.Transparent)
      .borderRadius(BSRadius.SM - 2)
      .onClick(() => {
        this.showAdjust = adjust;
      })
  }

  @Builder
  slider(label: ResourceStr, value: number, min: number, max: number,
         onMove: (value: number) => void) {
    Row({ space: 12 }) {
      Text(label)
        .fontSize(BSText.caption.size)
        .fontWeight(BSText.caption.weight)
        .fontColor(BSColor.textSecondary)
        .width(90)
        .textAlign(TextAlign.Start)
      Slider({ value: value, min: min, max: max, step: (max - min) / 100 })
        .layoutWeight(1)
        .selectedColor(BSColor.accent)
        .trackColor(BSColor.surfaceHigh)
        .onChange((moved: number) => {
          onMove(moved);
        })
    }
    .width('100%')
  }

  private static styleLabel(style: PhotoStyle): ResourceStr {
    switch (style) {
      case PhotoStyle.Mono:
        return $r('app.string.photo_mono');
      case PhotoStyle.Chrome:
        return $r('app.string.photo_chrome');
      case PhotoStyle.Fade:
        return $r('app.string.photo_fade');
      case PhotoStyle.Instant:
        return $r('app.string.photo_instant');
      default:
        return $r('app.string.photo_original');
    }
  }
}
