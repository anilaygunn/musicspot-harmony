import { AsyncImage } from './AsyncImage';
import { BSColor, BSRadius, BSText } from '../theme/Theme';

/** A picked artist or track, with the x that drops it again. */
@ComponentV2
export struct MusicChip {
  @Param name: string = '';
  @Param imageUrl: string | undefined = undefined;
  @Event onRemove: () => void = () => {
  };

  build() {
    Row({ space: 6 }) {
      AsyncImage({ url: this.imageUrl, side: 24, corner: 4 })
      Text(this.name)
        .fontSize(BSText.caption.size)
        .fontWeight(BSText.caption.weight)
        .fontColor(BSColor.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: 140 })
      SymbolGlyph($r('sys.symbol.xmark'))
        .fontSize(10)
        .fontWeight(FontWeight.Bold)
        .fontColor([BSColor.accent])
        .onClick(() => this.onRemove())
    }
    .padding({ left: 10, right: 10, top: 7, bottom: 7 })
    .backgroundColor(BSColor.accentSoft)
    .borderRadius(BSRadius.PILL)
  }
}

/** The read-only variant shown on the summary step and on a profile. */
@ComponentV2
export struct SummaryChip {
  @Param name: string = '';
  @Param imageUrl: string | undefined = undefined;

  build() {
    Row({ space: 6 }) {
      AsyncImage({ url: this.imageUrl, side: 24, corner: 4 })
      Text(this.name)
        .fontSize(BSText.caption.size)
        .fontWeight(BSText.caption.weight)
        .fontColor(BSColor.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: 160 })
    }
    .padding({ left: 10, right: 10, top: 7, bottom: 7 })
    .backgroundColor(BSColor.accentSoft)
    .borderRadius(BSRadius.PILL)
  }
}
