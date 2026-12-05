import { Strings } from '../../../core/util/Strings';
import { Conversation } from '../../../model/Message';
import { User } from '../../../model/User';
import { MessagesViewModel } from '../../../viewmodel/MessagesViewModel';
import { AsyncImage } from '../../component/AsyncImage';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';

/**
 * Conversations from people who are not friends yet. Accepting moves one into
 * the inbox and sends or accepts the friend request behind it; declining hides
 * it for good. Both decisions are the client's own — the backend has no notion
 * of a message request.
 */
@ComponentV2
export struct MessageRequestsSheet {
  @Require @Param vm: MessagesViewModel;
  @Event onOpen: (conversation: Conversation) => void = () => {
  };
  @Event onClose: () => void = () => {
  };

  @Local acceptingId: string | null = null;

  private async accept(request: Conversation): Promise<void> {
    this.acceptingId = request.id;
    await this.vm.acceptRequest(request);
    this.acceptingId = null;
    if (this.vm.messageRequests.length === 0) {
      this.onClose();
    }
  }

  private decline(request: Conversation): void {
    this.vm.declineRequest(request);
    if (this.vm.messageRequests.length === 0) {
      this.onClose();
    }
  }

  build() {
    Column() {
      Row() {
        Text($r('app.string.msg_requests_title'))
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
        Text($r('app.string.common_close'))
          .fontSize(BSText.body.size)
          .fontWeight(BSText.body.weight)
          .fontColor(BSColor.accent)
          .onClick(() => this.onClose())
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })

      if (this.vm.messageRequests.length === 0) {
        Column({ space: 16 }) {
          SymbolGlyph($r('sys.symbol.envelope_open'))
            .fontSize(40)
            .fontColor([BSColor.textSecondary])
          Text($r('app.string.msg_no_requests'))
            .fontSize(BSText.title3.size)
            .fontWeight(BSText.title3.weight)
            .fontFamily(BSText.title3.family)
            .fontColor(BSColor.textPrimary)
          Text($r('app.string.msg_requests_empty_body'))
            .fontSize(BSText.subhead.size)
            .fontWeight(BSText.subhead.weight)
            .fontColor(BSColor.textSecondary)
            .textAlign(TextAlign.Center)
            .padding({ left: 40, right: 40 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List() {
          ForEach(this.vm.messageRequests, (request: Conversation) => {
            ListItem() {
              this.requestRow(request)
            }
          }, (request: Conversation) => request.id)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }

  @Builder
  requestRow(request: Conversation) {
    Column() {
      // The preview is tappable so the message can be read before deciding.
      Row({ space: 12 }) {
        AsyncImage({ url: request.otherParticipant?.profileImageURL, side: 48, corner: 24 })
        Column({ space: 3 }) {
          Text(request.otherParticipant?.displayName ?? '')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textPrimary)
            .width('100%')
            .textAlign(TextAlign.Start)
          Text(`@${request.otherParticipant?.username ?? ''}`)
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.textSecondary)
            .width('100%')
            .textAlign(TextAlign.Start)
          if (request.lastMessage?.text !== undefined && request.lastMessage!.text!.length > 0) {
            Text(request.lastMessage!.text)
              .fontSize(13)
              .fontColor(BSColor.textSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
              .textAlign(TextAlign.Start)
              .margin({ top: 1 })
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .onClick(() => this.onOpen(request))

      Row({ space: 10 }) {
        Text($r('app.string.common_decline'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .textAlign(TextAlign.Center)
          .layoutWeight(1)
          .height(36)
          .backgroundColor(BSColor.surface)
          .borderRadius(BSRadius.PILL)
          .onClick(() => {
            this.decline(request);
          })

        if (this.acceptingId === request.id) {
          Row() {
            LoadingProgress()
              .width(20)
              .height(20)
              .color(BSColor.accent)
          }
          .layoutWeight(1)
          .height(36)
          .justifyContent(FlexAlign.Center)
        } else {
          Text($r('app.string.common_accept'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textInverse)
            .textAlign(TextAlign.Center)
            .layoutWeight(1)
            .height(36)
            .backgroundColor(BSColor.accent)
            .borderRadius(BSRadius.PILL)
            .onClick(() => {
              this.accept(request);
            })
        }
      }
      .width('100%')
      .margin({ top: 12, bottom: 16 })
    }
    .width('100%')
  }
}
