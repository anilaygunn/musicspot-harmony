import { AsyncImage } from './AsyncImage';
import { BSColor, BSText } from '../theme/Theme';

const ART_SIZE: number = 42;

/**
 * One search result. Artists get round art and no subtitle, tracks get square
 * art and the artist name underneath; the taste editor reuses both shapes.
 */
@ComponentV2
export struct MusicResultRow {
  @Param imageUrl: string | undefined = undefined;
  @Param title: string = '';
  @Param subtitle: string | undefined = undefined;
  @Param selected: boolean = false;
  @Param circular: boolean = false;
  @Event onTap: () => void = () => {
  };

  build() {
    Row({ space: 12 }) {
      AsyncImage({
        url: this.imageUrl,
        side: ART_SIZE,
        corner: this.circular ? ART_SIZE / 2 : 6
      })

      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(this.subtitle === undefined ? 15 : 14)
          .fontWeight(this.subtitle === undefined ? FontWeight.Normal : FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
        if (this.subtitle !== undefined) {
          Text(this.subtitle)
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.selected) {
        SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
          .fontSize(20)
          .fontColor([BSColor.accent])
      }
    }
    .width('100%')
    .padding({ left: 24, right: 24, top: 10, bottom: 10 })
    .backgroundColor(this.selected ? BSColor.accentSoft : Color.Transparent)
    .onClick(() => this.onTap())
  }
}
