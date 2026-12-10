import { util } from '@kit.ArkTS';
import { ApiError } from '../core/net/ApiError';
import { IWebSocketService } from '../core/net/WebSocketService';
import { IHaptics } from '../core/platform/Haptics';
import { IKeyValueStore, StoreKeys } from '../core/storage/KeyValueStore';
import { Debouncer } from '../core/util/Debouncer';
import { Drop } from '../model/Drop';
import { Message, MessagesPage } from '../model/Message';
import { ConversationRepository } from '../repository/ConversationRepository';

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

  connect(conversationId: string, currentUserId: string): void {
    this.conversationId = conversationId;
    this.currentUserId = currentUserId;
    this.messageText = this.prefs.getString(StoreKeys.chatDraft(conversationId), '');
    this.sockets.connectToChat(conversationId);

    this.sockets.onNewChatMessage = (message: Message) => {
      if (message.senderId === this.currentUserId) {
        return;
      }
      if (this.messages.some((m: Message) => m.id === message.id)) {
        return;
      }
      this.messages.push(message);
      this.scrollToBottomTrigger++;
      this.sockets.sendMarkRead();
    };

    this.sockets.onChatError = (message: string) => {
      for (let i = this.messages.length - 1; i >= 0; i--) {
        if (this.messages[i].isLocalEcho) {
          const removed: Message = this.messages[i];
          this.messages.splice(i, 1);
          this.setDraft(removed.text ?? '');
          break;
        }
      }
      this.fail(message);
    };
  }

  disconnect(): void {
    this.sockets.disconnectChat();
  }

  async loadMessages(): Promise<void> {
    if (this.isLoading) {
      return;
    }
    this.isLoading = true;
    this.oldestMessageId = null;
    try {
      const page: MessagesPage = await this.conversations.messages(this.conversationId);
      this.messages = page.messages;
      this.hasMore = page.hasMore;
      this.oldestMessageId = this.messages.length > 0 ? this.messages[0].id : null;
      this.scrollToBottomTrigger++;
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
      this.messages = page.messages.concat(this.messages);
      this.hasMore = page.hasMore;
      this.oldestMessageId = this.messages.length > 0 ? this.messages[0].id : null;
    } catch (err) {
    }
    this.isLoadingMore = false;
  }

  sendMessage(): void {
    const text: string = this.messageText.trim();
    if (text.length === 0) {
      return;
    }
    this.messageText = '';
    this.clearDraft();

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

  private fail(message: string): void {
    this.errorMessage = message;
    this.showError = true;
  }
}
