import { DateUtil } from '../../../core/util/DateUtil';
import { Comment, Drop } from '../../../model/Drop';
import { User } from '../../../model/User';
import { AppState } from '../../../viewmodel/AppState';
import { FeedViewModel } from '../../../viewmodel/FeedViewModel';
import { AsyncImage } from '../../component/AsyncImage';
import { CommentRow } from '../../component/CommentRow';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';

/** The drop sheet: the song, who dropped it, and the comment thread. */
@ComponentV2
export struct DropDetailSheet {
  @Require @Param vm: FeedViewModel;
  @Require @Param appState: AppState;
  @Event onClose: () => void = () => {
  };

  @Local commentText: string = '';

  aboutToAppear(): void {
    this.vm.loadDetailComments();
  }

  /**
   * The ViewModel hands the text back when the content filter rejects it, so
   * the user can edit instead of retyping.
   */
  @Monitor('vm.commentDraftToRestore')
  onDraftRestored(): void {
    const draft: string | null = this.vm.commentDraftToRestore;
    if (draft !== null) {
      this.commentText = draft;
      this.vm.commentDraftToRestore = null;
    }
  }

  private submitComment(): void {
    const text: string = this.commentText.trim();
    const user: User | null = this.appState.currentUser;
    if (text.length === 0 || user === null) {
      return;
    }
    this.commentText = '';
    this.vm.postComment(text, user);
  }

  build() {
    Column() {
      // Header
      Row() {
        Text($r('app.string.feed_drop_title'))
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
        SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
          .fontSize(22)
          .fontColor([BSColor.textSecondary])
          .onClick(() => this.onClose())
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 8, bottom: 8 })

      if (this.vm.selectedDrop !== null) {
        Scroll() {
          Column() {
            this.songHeader(this.vm.selectedDrop!)

            Divider()
              .strokeWidth(1)
              .color(BSColor.hairline)

            this.dropperRow(this.vm.selectedDrop!)

            if (this.vm.selectedDrop!.note !== undefined) {
              Text(this.vm.selectedDrop!.note)
                .fontSize(BSText.body.size)
                .fontWeight(BSText.body.weight)
                .fontColor(BSColor.textPrimary)
                .width('100%')
                .textAlign(TextAlign.Start)
                .padding({ left: 20, right: 20, bottom: 12 })
            }

            if (this.vm.selectedDrop!.imageUrl !== undefined) {
              Image(this.vm.selectedDrop!.imageUrl)
                .width('100%')
                .constraintSize({ maxHeight: 360 })
                .objectFit(ImageFit.Contain)
                .borderRadius(BSRadius.MD)
                .draggable(false)
                .padding({ left: 20, right: 20 })
                .margin({ bottom: 12 })
            }

            Divider()
              .strokeWidth(1)
              .color(BSColor.hairline)

            if (this.vm.isLoadingDetailComments) {
              LoadingProgress()
                .width(28)
                .height(28)
                .color(BSColor.accent)
                .margin(24)
            } else if (this.vm.detailComments.length === 0) {
              Text($r('app.string.feed_no_comments'))
                .fontSize(BSText.subhead.size)
                .fontWeight(BSText.subhead.weight)
                .fontColor(BSColor.textSecondary)
                .padding(24)
            } else {
              ForEach(this.vm.detailComments, (comment: Comment) => {
                Column() {
                  CommentRow({ comment: comment })
                  Divider()
                    .strokeWidth(1)
                    .color(BSColor.hairline)
                    .padding({ left: 64 })
                }
              }, (comment: Comment) => comment.id)
            }
          }
          .width('100%')
        }
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }

      // Comment bar
      Row({ space: 12 }) {
        TextInput({ text: $$this.commentText, placeholder: $r('app.string.feed_add_comment') })
          .fontSize(BSText.body.size)
          .fontColor(BSColor.textPrimary)
          .placeholderColor(BSColor.textTertiary)
          .height(44)
          .backgroundColor(BSColor.surface)
          .borderRadius(BSRadius.PILL)
          .padding({ left: 14, right: 14 })
          .layoutWeight(1)

        if (this.vm.isPostingComment) {
          LoadingProgress()
            .width(22)
            .height(22)
            .color(BSColor.accent)
        } else {
          SymbolGlyph($r('sys.symbol.paperplane_fill'))
            .fontSize(20)
            .fontColor([this.commentText.length === 0 ? BSColor.textTertiary : BSColor.accent])
            .onClick(() => {
              this.submitComment();
            })
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .backgroundColor(BSColor.bgSecondary)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }

  @Builder
  songHeader(drop: Drop) {
    Row({ space: 16 }) {
      AsyncImage({ url: drop.song.albumArtURL, side: 72, corner: 10 })
      Column({ space: 4 }) {
        Text(drop.song.title)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(BSColor.textPrimary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(drop.song.artistName)
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontColor(BSColor.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Start)
        if (drop.song.albumName !== undefined) {
          Text(drop.song.albumName)
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.textSecondary)
            .width('100%')
            .textAlign(TextAlign.Start)
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(20)
  }

  @Builder
  dropperRow(drop: Drop) {
    Row({ space: 12 }) {
      AsyncImage({ url: drop.user.profileImageURL, side: 36, corner: 18 })
      Column({ space: 2 }) {
        Text(drop.user.displayName)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(DateUtil.timeAgo(drop.createdAt))
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
  }
}
