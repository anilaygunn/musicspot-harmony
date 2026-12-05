import { BSColor } from '../theme/Theme';

/**
 * Remote image with a placeholder.
 *
 * iOS needed an ImageCache plus a 50 MB URLCache behind AsyncImageView;
 * ArkUI's Image loads and caches network URLs itself, so this component is
 * only the frame, the clip and the fallback glyph.
 */
@ComponentV2
export struct AsyncImage {
  @Param url: string | undefined = undefined;
  /** `size` is a universal ArkUI attribute, so the side length needs another name. */
  @Param side: number = 60;
  @Param corner: number = 10;
  /** Shown while there is no URL at all; a music note reads as "a track". */
  @Param placeholder: string = '♪';

  build() {
    Stack() {
      if (this.url !== undefined && this.url.length > 0) {
        Image(this.url)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .draggable(false)
      } else {
        Text(this.placeholder)
          .fontSize(this.side * 0.35)
          .fontColor(BSColor.textTertiary)
          .opacity(0.5)
      }
    }
    .width(this.side)
    .height(this.side)
    .backgroundColor(BSColor.surfaceHigh)
    .borderRadius(this.corner)
    .clip(true)
  }
}
