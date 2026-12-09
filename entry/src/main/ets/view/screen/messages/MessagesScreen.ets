import { Di } from '../../../di/Container';
import { Strings } from '../../../core/util/Strings';
import { Conversation } from '../../../model/Message';
import { AppState } from '../../../viewmodel/AppState';
import { MessagesViewModel } from '../../../viewmodel/MessagesViewModel';
import { ConversationRow } from '../../component/ConversationRow';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';
import { ChatScreen } from './ChatScreen';
import { MessageRequestsSheet } from './MessageRequestsSheet';

const CHAT_ROUTE: string = 'chat';

@ComponentV2
export struct MessagesScreen {
  @Require @Param appState: AppState;
  /** Set when a notification asked for one conversation in particular. */
  @Param openConversationId: string | null = null;
  /** Lets the shell hide the tab bar while a chat is open, as on iOS. */
  @Event onInChatChange: (inChat: boolean) => void = () => {
  };
  @Event onConversationOpened: () => void = () => {
  };

  @Local vm: MessagesViewModel = Di.get().newMessagesViewModel();
  @Local selected: Conversation | null = null;
  @Local showRequests: boolean = false;
  @Local refreshing: boolean = false;
  private stack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.start();
  }

  private async start(): Promise<void> {
    await this.vm.loadConversations();
    // A notification may have named a conversation before this tab existed.
    this.openRequested();
  }

  @Monitor('openConversationId')
  onOpenRequested(): void {
    this.openRequested();
  }

  /** Looks in the loaded lists, reloading once in case it is brand new. */
  private async openRequested(): Promise<void> {
    const wanted: string | null = this.openConversationId;
    if (wanted === null) {
      return;
    }
    this.onConversationOpened();
    let hit: Conversation | undefined = this.find(wanted);
    if (hit === undefined) {
      await this.vm.loadConversations();
      hit = this.find(wanted);
    }
    if (hit !== undefined) {
      this.selected = hit;
    }
  }

  private find(id: string): Conversation | undefined {
    return this.vm.conversations.find((c: Conversation) => c.id === id);
  }

  aboutToDisappear(): void {
    this.vm.dispose();
  }

  /**
   * Pushes only. Going back is one pop, done by whoever triggered it: the
   * header chevron pops explicitly, the system back lets NavDestination pop
   * and onBackPressed just clears the selection.
   */
  @Monitor('selected')
  onSelectionChange(): void {
    const open: boolean = this.selected !== null;
    if (open) {
      this.stack.pushPathByName(CHAT_ROUTE, null);
    }
    this.onInChatChange(open);
    if (!open) {
      // Coming back from a chat: unread counts and the last message moved on.
      this.vm.loadConversations();
    }
  }

  private async refresh(): Promise<void> {
    await this.vm.loadConversations();
    this.refreshing = false;
  }

  @Builder
  requestsSheet() {
    MessageRequestsSheet({
      vm: this.vm,
      onOpen: (conversation: Conversation) => {
        this.showRequests = false;
        this.selected = conversation;
      },
      onClose: () => {
        this.showRequests = false;
      }
    })
  }

  @Builder
  destination(name: string) {
    NavDestination() {
      if (name === CHAT_ROUTE && this.selected !== null) {
        ChatScreen({
          conversation: this.selected,
          appState: this.appState,
          onBack: () => {
            this.stack.pop();
            this.selected = null;
          }
        })
      }
    }
    .hideTitleBar(true)
    .backgroundColor(BSColor.bgPrimary)
    .onBackPressed((): boolean => {
      this.selected = null;
      return false;
    })
  }

  build() {
    Navigation(this.stack) {
      Column() {
        Text($r('app.string.msg_title'))
          .fontSize(BSText.title1.size)
          .fontWeight(BSText.title1.weight)
          .fontFamily(BSText.title1.family)
          .fontColor(BSColor.textPrimary)
          .width('100%')
          .textAlign(TextAlign.Start)
          .padding({ left: 20, right: 20, top: 12, bottom: 8 })

        if (this.vm.isLoading && this.vm.conversations.length === 0) {
          Column() {
            LoadingProgress()
              .width(32)
              .height(32)
              .color(BSColor.accent)
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.vm.conversations.length === 0) {
          this.emptyState()
        } else {
          Refresh({ refreshing: $$this.refreshing }) {
            List() {
              if (this.vm.messageRequests.length > 0) {
                ListItem() {
                  this.requestsBanner()
                }
              }

              ForEach(this.vm.mainConversations, (conversation: Conversation) => {
                ListItem() {
                  ConversationRow({ conversation: conversation })
                }
                .onClick(() => {
                  this.selected = conversation;
                })
              }, (conversation: Conversation) => conversation.id)
            }
            .width('100%')
            .height('100%')
            .padding({ left: 16, right: 16 })
            .scrollBar(BarState.Off)
          }
          .layoutWeight(1)
          .onRefreshing(() => {
            this.refresh();
          })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(BSColor.bgPrimary)
      .bindSheet($$this.showRequests, this.requestsSheet(), {
        height: SheetSize.MEDIUM,
        dragBar: true,
        showClose: false
      })
    }
    .hideTitleBar(true)
    .mode(NavigationMode.Stack)
    .navDestination(this.destination)
    .backgroundColor(BSColor.bgPrimary)
  }

  @Builder
  requestsBanner() {
    Row({ space: 12 }) {
      Stack() {
        SymbolGlyph($r('sys.symbol.envelope_fill'))
          .fontSize(18)
          .fontColor([BSColor.accent])
      }
      .width(44)
      .height(44)
      .backgroundColor(BSColor.accentSoft)
      .borderRadius(22)

      Column({ space: 2 }) {
        Text($r('app.string.msg_requests_title'))
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(Strings.format($r('app.string.msg_pending_requests'), this.vm.messageRequests.length))
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor([BSColor.textSecondary])
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
    .onClick(() => {
      this.showRequests = true;
    })
  }

  @Builder
  emptyState() {
    Column({ space: 16 }) {
      SymbolGlyph($r('sys.symbol.ellipsis_message_fill'))
        .fontSize(48)
        .fontColor([BSColor.textSecondary])
      Text($r('app.string.msg_empty_title'))
        .fontSize(BSText.title3.size)
        .fontWeight(BSText.title3.weight)
        .fontFamily(BSText.title3.family)
        .fontColor(BSColor.textPrimary)
      Text($r('app.string.msg_empty_body'))
        .fontSize(BSText.subhead.size)
        .fontWeight(BSText.subhead.weight)
        .fontColor(BSColor.textSecondary)
        .textAlign(TextAlign.Center)
        .padding({ left: 40, right: 40 })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }
}
