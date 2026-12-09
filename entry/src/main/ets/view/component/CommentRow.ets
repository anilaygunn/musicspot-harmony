import { DateUtil } from '../../core/util/DateUtil';
import { Comment } from '../../model/Drop';
import { ReportTargetType } from '../../repository/ReportRepository';
import { ReportSheet } from '../screen/ReportSheet';
import { AsyncImage } from './AsyncImage';
import { BSColor, BSText } from '../theme/Theme';

/**
 * One comment. A comment still in flight (temp_ id) is dimmed and shows a
 * spinner instead of the report button, so an optimistic row never looks
 * like it is already posted.
 */
@ComponentV2
export struct CommentRow {
  @Require @Param comment: Comment;
  @Local showReport: boolean = false;

  @Builder
  reportSheet() {
    ReportSheet({
      targetType: ReportTargetType.Comment,
      targetId: this.comment.id,
      onClose: () => {
        this.showReport = false;
      }
    })
  }

  build() {
    Row({ space: 10 }) {
      AsyncImage({ url: this.comment.user.profileImageURL, side: 34, corner: 17 })
        .opacity(this.comment.isPending ? 0.45 : 1)

      Column({ space: 4 }) {
        Row({ space: 4 }) {
          Text(this.comment.user.displayName)
            .fontSize(13)
            .fontWeight(this.comment.isPending ? FontWeight.Normal : FontWeight.Medium)
            .fontColor(this.comment.isPending ? BSColor.textTertiary : BSColor.textPrimary)
          Text('·')
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.textTertiary)
          Text(DateUtil.timeAgo(this.comment.createdAt))
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(this.comment.isPending ? BSColor.textTertiary : BSColor.textSecondary)
        }
        .width('100%')

        Text(this.comment.text)
          .fontSize(14)
          .fontColor(this.comment.isPending ? BSColor.textTertiary : BSColor.textPrimary)
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.comment.isPending) {
        LoadingProgress()
          .width(16)
          .height(16)
          .color(BSColor.textTertiary)
      } else {
        SymbolGlyph($r('sys.symbol.flag'))
          .fontSize(13)
          .fontColor([BSColor.textTertiary])
          .onClick(() => {
            this.showReport = true;
          })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ left: 20, right: 20, top: 10, bottom: 10 })
    .bindSheet($$this.showReport, this.reportSheet(), {
      height: SheetSize.FIT_CONTENT,
      showClose: false
    })
  }
}
