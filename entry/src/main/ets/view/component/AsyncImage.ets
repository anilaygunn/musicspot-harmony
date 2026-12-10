import { BSColor } from '../theme/Theme';

@ComponentV2
export struct AsyncImage {
  @Param url: string | undefined = undefined;
  @Param side: number = 60;
  @Param corner: number = 10;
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
