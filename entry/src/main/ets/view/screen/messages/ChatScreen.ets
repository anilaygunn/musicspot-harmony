import { Di } from '../../../di/Container';
import { Conversation, Message } from '../../../model/Message';
import { User } from '../../../model/User';
import { AppState } from '../../../viewmodel/AppState';
import { ChatViewModel } from '../../../viewmodel/ChatViewModel';
import { AsyncImage } from '../../component/AsyncImage';
import { ChatBubble } from '../../component/ChatBubble';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';

/**
 * One conversation. History comes over REST; everything live, including
 * sending, goes through the chat socket. Leaving the screen disconnects it.
 */
@ComponentV2
export struct ChatScreen {
  @Require @Param conversation: Conversation;
  @Require @Param appState: AppState;
  @Event onBack: () => void = () => {
  };

  @Local vm: ChatViewModel = Di.get().newChatViewModel();
  /**
   * Mirror for the input box. The ViewModel writes messageText itself — it
   * empties it on send and puts the text back when the content filter rejects
   * a message — and those writes have to reach the box.
   */
  @Local draft: string = '';
  private scroller: Scroller = new Scroller();

  private currentUserId(): string {
    return this.appState.currentUser?.id ?? '';
  }

  private other(): User | undefined {
    return this.conversation.otherParticipant;
  }

  aboutToAppear(): void {
    // A push for the thread being read should not raise a banner; the push
    // extension reads this when it lands.
    Di.get().notifications.activeConversationId = this.conversation.id;
    this.vm.connect(this.conversation.id, this.currentUserId());
    this.vm.loadMessages();
  }

  aboutToDisappear(): void {
    Di.get().notifications.activeConversationId = null;
    this.vm.disconnect();
  }

  @Monitor('vm.messageText')
  onDraftChanged(): void {
    if (this.draft !== this.vm.messageText) {
      this.draft = this.vm.messageText;
    }
  }

  @Monitor('vm.scrollToBottomTrigger')
  onScrollRequested(): void {
    this.scroller.scrollEdge(Edge.Bottom);
  }

  @Monitor('vm.showError')
  onErrorRaised(): void {
    if (!this.vm.showError) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: $r('app.string.common_error'),
      message: this.vm.errorMessage ?? '',
      confirm: {
        value: $r('app.string.common_ok'),
        action: () => {
          this.vm.dismissError();
        }
      }
    });
  }

  private canSend(): boolean {
    return this.draft.trim().length > 0;
  }

  build() {
    Column() {
      // Header — iOS put this in the navigation bar's principal slot.
      Row({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor([BSColor.textPrimary])
          .width(32)
          .height(32)
          .onClick(() => this.onBack())
        AsyncImage({ url: this.other()?.profileImageURL, side: 32, corner: 16 })
        Column() {
          Text(this.other()?.displayName ?? '')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textPrimary)
            .width('100%')
            .textAlign(TextAlign.Start)
          Text(`@${this.other()?.username ?? ''}`)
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
      .padding({ left: 12, right: 16, top: 8, bottom: 8 })
      .backgroundColor(BSColor.bgPrimary)

      Divider()
        .strokeWidth(1)
        .color(BSColor.hairline)

      List({ space: 2, scroller: this.scroller }) {
        if (this.vm.hasMore) {
          ListItem() {
            if (this.vm.isLoadingMore) {
              LoadingProgress()
                .width(24)
                .height(24)
                .color(BSColor.accent)
            } else {
              Text($r('app.string.msg_load_previous'))
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
                .onClick(() => {
                  this.vm.loadMore();
                })
            }
          }
          .padding({ top: 8, bottom: 8 })
        }

        ForEach(this.vm.messages, (message: Message) => {
          ListItem() {
            ChatBubble({
              message: message,
              mine: message.senderId === this.currentUserId(),
              senderImageUrl: message.senderId === this.currentUserId()
                ? this.appState.currentUser?.profileImageURL
                : this.other()?.profileImageURL
            })
          }
        }, (message: Message) => message.id)
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .scrollBar(BarState.Off)

      // Input bar
      Row({ space: 12 }) {
        TextArea({ text: $$this.draft, placeholder: $r('app.string.msg_input_placeholder') })
          .fontSize(BSText.body.size)
          .fontColor(BSColor.textPrimary)
          .placeholderColor(BSColor.textTertiary)
          .backgroundColor(BSColor.surface)
          .borderRadius(BSRadius.MD)
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .constraintSize({ minHeight: 44, maxHeight: 120 })
          .layoutWeight(1)
          .onChange((value: string) => {
            this.vm.messageText = value;
          })

        SymbolGlyph($r('sys.symbol.paperplane_fill'))
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor([this.canSend() ? BSColor.accent : BSColor.textTertiary])
          .onClick(() => {
            if (this.canSend()) {
              this.vm.sendMessage();
            }
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .backgroundColor(BSColor.bgSecondary)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
