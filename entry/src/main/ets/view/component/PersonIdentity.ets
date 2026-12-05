import { AsyncImage } from './AsyncImage';
import { BSColor, BSText } from '../theme/Theme';

/**
 * Avatar plus display name and handle, the left half of every people row.
 * The whole block is one tap target, because on iOS both the picture and the
 * name opened the profile.
 */
@ComponentV2
export struct PersonIdentity {
  @Param displayName: string = '';
  @Param username: string = '';
  @Param imageUrl: string | undefined = undefined;
  @Param side: number = 52;
  @Event onTap: () => void = () => {
  };

  build() {
    Row({ space: 12 }) {
      AsyncImage({ url: this.imageUrl, side: this.side, corner: this.side / 2 })
      Column({ space: 3 }) {
        Text(this.displayName)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(`@${this.username}`)
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .layoutWeight(1)
    .onClick(() => this.onTap())
  }
}
