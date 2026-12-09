import { util } from '@kit.ArkTS';
import { ApiError } from '../core/net/ApiError';
import { IWebSocketService } from '../core/net/WebSocketService';
import { IHaptics } from '../core/platform/Haptics';
import { IKeyValueStore, StoreKeys } from '../core/storage/KeyValueStore';
import { Debouncer } from '../core/util/Debouncer';
import { Drop } from '../model/Drop';
import { Message, MessagesPage } from '../model/Message';
import { ConversationRepository } from '../repository/ConversationRepository';

/**
 * One conversation. History comes over REST, everything live goes through the
 * chat socket — sending is socket-only, as on iOS.
 */
const DRAFT_DEBOUNCE_MS: number = 500;

@ObservedV2
export class ChatViewModel {
  @Trace messages: Message[] = [];
  @Trace messageText: string = '';
  @Trace isLoading: boolean = false;
  @Trace isLoadingMore: boolean = false;
  @Trace hasMore: boolean = true;
  @Trace showError: boolean = false;
  @Trace errorMessage: string | null = null;
  /** Bumped whenever the list should jump to the newest message. */
  @Trace scrollToBottomTrigger: number = 0;
  @Trace conversationId: string = '';

  private conversations: ConversationRepository;
  private sockets: IWebSocketService;
  private haptics: IHaptics;
  private prefs: IKeyValueStore;

  private oldestMessageId: string | null = null;
  private currentUserId: string = '';
  private draftSave: Debouncer = new Debouncer();

  constructor(conversations: ConversationRepository, sockets: IWebSocketService,
              haptics: IHaptics, prefs: IKeyValueStore) {
    this.conversations = conversations;
    this.sockets = sockets;
    this.haptics = haptics;
    this.prefs = prefs;
  }

  /**
   * An unsent message is the one thing in a chat worth keeping: it is the only
   * text here that the user wrote and nobody else has a copy of. Stored per
   * conversation, so switching threads keeps both drafts.
   */
  setDraft(text: string): void {
    this.messageText = text;
    const key: string = StoreKeys.chatDraft(this.conversationId);
    this.draftSave.run(DRAFT_DEBOUNCE_MS, () => {
      this.prefs.putAndFlush(key, text);
    });
  }

  private clearDraft(): void {
    this.draftSave.cancel();
    this.prefs.remove(StoreKeys.chatDraft(this.conversationId));
  }

  // MARK: - Connect

  connect(conversationId: string, currentUserId: string): void {
    this.conversationId = conversationId;
    this.currentUserId = currentUserId;
    this.messageText = this.prefs.getString(StoreKeys.chatDraft(conversationId), '');
    this.sockets.connectToChat(conversationId);

    this.sockets.onNewChatMessage = (message: Message) => {
      // Own messages were already added locally on send.
      if (message.senderId === this.currentUserId) {
        return;
      }
      // Dedup: it may already be here from the REST load.
      if (this.messages.some((m: Message) => m.id === message.id)) {
        return;
      }
      this.messages.push(message);
      this.scrollToBottomTrigger++;
      // The user is looking at the thread, so mark it read.
      this.sockets.sendMarkRead();
    };

    // OBJECTIONABLE_CONTENT from the backend's content filter: take the message
    // back out of the list and return the text so it can be rewritten.
    this.sockets.onChatError = (message: string) => {
      for (let i = this.messages.length - 1; i >= 0; i--) {
        if (this.messages[i].isLocalEcho) {
          const removed: Message = this.messages[i];
          this.messages.splice(i, 1);
          // Rejected by the content filter: give the text back, draft included.
          this.setDraft(removed.text ?? '');
          break;
        }
      }
      this.fail(message);
    };
  }

  disconnect(): void {
    // Also clears onNewChatMessage and onChatError.
    this.sockets.disconnectChat();
  }

  // MARK: - History (cursor paging, not page numbers)

  async loadMessages(): Promise<void> {
    if (this.isLoading) {
      return;
    }
    this.isLoading = true;
    this.oldestMessageId = null;
    try {
      const page: MessagesPage = await this.conversations.messages(this.conversationId);
      // The API already returns oldest to newest.
      this.messages = page.messages;
      this.hasMore = page.hasMore;
      this.oldestMessageId = this.messages.length > 0 ? this.messages[0].id : null;
      this.scrollToBottomTrigger++;
      // The REST read marks them read server-side; mirror that to the socket.
      this.sockets.sendMarkRead();
    } catch (err) {
      this.fail(ApiError.describe(err));
    }
    this.isLoading = false;
  }

  async loadMore(): Promise<void> {
    if (this.isLoadingMore || !this.hasMore) {
      return;
    }
    this.isLoadingMore = true;
    try {
      const page: MessagesPage =
        await this.conversations.messages(this.conversationId, this.oldestMessageId ?? undefined);
      // Prepend the older block to stay chronological; no scroll trigger,
      // the user is reading upwards.
      this.messages = page.messages.concat(this.messages);
      this.hasMore = page.hasMore;
      this.oldestMessageId = this.messages.length > 0 ? this.messages[0].id : null;
    } catch (err) {
      // Keep what is already loaded.
    }
    this.isLoadingMore = false;
  }

  // MARK: - Send

  sendMessage(): void {
    const text: string = this.messageText.trim();
    if (text.length === 0) {
      return;
    }
    this.messageText = '';
    this.clearDraft();

    // Shown straight away as a confirmed local message — no pending state.
    // The local_ prefix is what Message.isLocalEcho reads, and the server's
    // echo of this message is skipped by sender id.
    this.messages.push(new Message({
      id: `local_${util.generateRandomUUID(true)}`,
      conversationId: this.conversationId,
      senderId: this.currentUserId,
      text: text,
      createdAt: Date.now()
    }));
    this.scrollToBottomTrigger++;

    this.haptics.light();
    this.sockets.sendChatMessage(text);
  }

  shareDrop(drop: Drop): void {
    this.sockets.sendDropShare(drop);
  }

  dismissError(): void {
    this.errorMessage = null;
    this.showError = false;
  }

  /** iOS kept these in sync with a didSet; ArkTS has no property observer. */
  private fail(message: string): void {
    this.errorMessage = message;
    this.showError = true;
  }
}
