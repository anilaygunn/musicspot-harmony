import { Song } from '../../model/Song';
import { AsyncImage } from './AsyncImage';
import { BSColor, BSText } from '../theme/Theme';

/** A pickable song — shared by the drop search results and the trending list. */
@ComponentV2
export struct SongRow {
  @Require @Param song: Song;
  @Event onTap: () => void = () => {
  };

  build() {
    Row({ space: 14 }) {
      AsyncImage({ url: this.song.albumArtURL, side: 48, corner: 8 })
      Column({ space: 3 }) {
        Text(this.song.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(this.song.artistName)
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontColor(BSColor.textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(12)
        .fontColor([BSColor.textSecondary])
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
    .onClick(() => this.onTap())
  }
}
