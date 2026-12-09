import { DateUtil } from '../../core/util/DateUtil';
import { Drop } from '../../model/Drop';
import { Message } from '../../model/Message';
import { ReportTargetType } from '../../repository/ReportRepository';
import { ReportSheet } from '../screen/ReportSheet';
import { AsyncImage } from './AsyncImage';
import { BSColor, BSRadius, BSText } from '../theme/Theme';

const CORNER: number = 18;
/** The one tight corner that points at the sender. */
const TAIL: number = 6;
const GUTTER: number = 50;

/** A shared drop, rendered inside a bubble. */
@ComponentV2
export struct SharedDropCard {
  @Require @Param drop: Drop;
  @Param mine: boolean = false;

  build() {
    Row({ space: 12 }) {
      AsyncImage({ url: this.drop.song.albumArtURL, side: 44, corner: 8 })
      Column({ space: 3 }) {
        Text($r('app.string.msg_shared_drop'))
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(this.drop.song.title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(this.drop.song.artistName)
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
    .constraintSize({ maxWidth: 220 })
    .padding(12)
    .backgroundColor(this.mine ? BSColor.accentSoft : BSColor.surface)
    .borderRadius(BSRadius.MD)
  }
}

/**
 * One message. Mine sit right with an ink fill, theirs left on surface.
 * iOS drew the tail with a custom Shape; here it is simply the one corner
 * given a small radius.
 */
@ComponentV2
export struct ChatBubble {
  @Require @Param message: Message;
  @Param mine: boolean = false;
  @Param senderImageUrl: string | undefined = undefined;

  @Local showReport: boolean = false;

  @Builder
  reportSheet() {
    ReportSheet({
      targetType: ReportTargetType.Message,
      targetId: this.message.id,
      onClose: () => {
        this.showReport = false;
      }
    })
  }

  build() {
    Row({ space: 8 }) {
      if (this.mine) {
        Blank()
          .constraintSize({ minWidth: GUTTER })
      } else {
        AsyncImage({ url: this.senderImageUrl, side: 30, corner: 15 })
      }

      Column({ space: 4 }) {
        if (this.message.drop !== undefined) {
          SharedDropCard({ drop: this.message.drop, mine: this.mine })
        } else if (this.message.text !== undefined) {
          Text(this.message.text)
            .fontSize(15)
            .fontColor(this.mine ? BSColor.textInverse : BSColor.textPrimary)
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .backgroundColor(this.mine ? BSColor.accent : BSColor.surface)
            .borderRadius({
              topLeft: CORNER,
              topRight: CORNER,
              bottomLeft: this.mine ? CORNER : TAIL,
              bottomRight: this.mine ? TAIL : CORNER
            })
        }

        Text(DateUtil.timeAgo(this.message.createdAt))
          .fontSize(10)
          .fontColor(BSColor.textTertiary)
          .padding({ left: 4, right: 4 })
      }
      .alignItems(this.mine ? HorizontalAlign.End : HorizontalAlign.Start)
      // Long press reports — only ever the other side's messages, same as the
      // iOS context menu, which had no items on your own.
      .gesture(
        LongPressGesture()
          .onAction(() => {
            if (!this.mine) {
              this.showReport = true;
            }
          })
      )
      .bindSheet($$this.showReport, this.reportSheet(), {
        height: SheetSize.FIT_CONTENT,
        showClose: false
      })

      if (this.mine) {
        AsyncImage({ url: this.senderImageUrl, side: 30, corner: 15 })
      } else {
        Blank()
          .constraintSize({ minWidth: GUTTER })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Bottom)
    .padding({ top: 2, bottom: 2 })
  }
}
