import { AppEvent, EventSubscriptions } from '../core/events/EventBus';
import { IKeyValueStore, StoreKeys } from '../core/storage/KeyValueStore';
import { Conversation } from '../model/Message';
import { FriendRequest, User } from '../model/User';
import { ConversationRepository } from '../repository/ConversationRepository';
import { FriendRepository } from '../repository/FriendRepository';

/**
 * The inbox, split into real conversations and message requests. Whether a
 * request was accepted or declined is a client-side decision, kept across
 * sessions — the backend has no concept of it.
 */
@ObservedV2
export class MessagesViewModel {
  @Trace conversations: Conversation[] = [];
  @Trace isLoading: boolean = false;
  @Trace errorMessage: string | null = null;
  @Trace pendingFriendRequests: FriendRequest[] = [];

  @Trace private acceptedIds: Set<string> = new Set<string>();
  @Trace private declinedIds: Set<string> = new Set<string>();

  private conversationsApi: ConversationRepository;
  private friends: FriendRepository;
  private prefs: IKeyValueStore;
  private subscriptions: EventSubscriptions = new EventSubscriptions();

  constructor(conversationsApi: ConversationRepository, friends: FriendRepository,
              prefs: IKeyValueStore) {
    this.conversationsApi = conversationsApi;
    this.friends = friends;
    this.prefs = prefs;
    this.loadPersistedDecisions();

    // A new message (inbox socket or foreground push) refreshes requests and
    // unread counts without the user doing anything.
    this.subscriptions.add(AppEvent.InboxDidChange, () => {
      this.loadConversations();
    });
  }

  dispose(): void {
    this.subscriptions.clear();
  }

  // MARK: - Derived lists

  /** Friends, plus whoever's request was explicitly accepted. */
  get mainConversations(): Conversation[] {
    return this.conversations.filter((c: Conversation) =>
      c.isFriend || this.acceptedIds.has(c.id));
  }

  get messageRequests(): Conversation[] {
    return this.conversations.filter((c: Conversation) =>
      !c.isFriend && !this.acceptedIds.has(c.id) && !this.declinedIds.has(c.id));
  }

  get friendRequestCount(): number {
    return this.pendingFriendRequests.length;
  }

  // MARK: - Load

  async loadConversations(): Promise<void> {
    if (this.isLoading) {
      return;
    }
    this.isLoading = true;
    // Both start together; either failure keeps the previous list.
    const conversationsPromise: Promise<Conversation[]> = this.conversationsApi.conversations();
    const requestsPromise: Promise<FriendRequest[]> = this.friends.requests();
    try {
      this.conversations = await conversationsPromise;
    } catch (err) {
      // keep what is on screen
    }
    try {
      this.pendingFriendRequests = await requestsPromise;
    } catch (err) {
      // keep what is on screen
    }
    this.isLoading = false;
  }

  async loadFriendRequests(): Promise<void> {
    try {
      this.pendingFriendRequests = await this.friends.requests();
    } catch (err) {
      // keep what is on screen
    }
  }

  refresh(): Promise<void> {
    return this.loadConversations();
  }

  // MARK: - Request actions

  /**
   * Accept moves the conversation into the inbox at once, then either accepts
   * this person's pending friend request or sends them one.
   */
  async acceptRequest(conversation: Conversation): Promise<void> {
    const other: User | undefined = conversation.otherParticipant;
    if (other === undefined) {
      return;
    }
    this.acceptedIds.add(conversation.id);
    this.persistDecisions();

    const pending: FriendRequest | undefined =
      this.pendingFriendRequests.find((r: FriendRequest) => r.sender.id === other.id);
    try {
      if (pending !== undefined) {
        await this.friends.acceptRequest(pending.id);
        this.pendingFriendRequests =
          this.pendingFriendRequests.filter((r: FriendRequest) => r.id !== pending.id);
      } else {
        await this.friends.sendRequest(other.id);
      }
    } catch (err) {
      // The conversation stays accepted locally either way.
    }
  }

  /** Decline hides the conversation from both lists, now and in future sessions. */
  declineRequest(conversation: Conversation): void {
    this.declinedIds.add(conversation.id);
    this.persistDecisions();
  }

  // MARK: - Persistence

  private loadPersistedDecisions(): void {
    this.acceptedIds = MessagesViewModel.toSet(
      this.prefs.getStringArray(StoreKeys.ACCEPTED_MESSAGE_REQUESTS));
    this.declinedIds = MessagesViewModel.toSet(
      this.prefs.getStringArray(StoreKeys.DECLINED_MESSAGE_REQUESTS));
  }

  private persistDecisions(): void {
    this.prefs.putStringArray(StoreKeys.ACCEPTED_MESSAGE_REQUESTS, Array.from(this.acceptedIds));
    this.prefs.putStringArray(StoreKeys.DECLINED_MESSAGE_REQUESTS, Array.from(this.declinedIds));
  }

  private static toSet(values: string[]): Set<string> {
    const set: Set<string> = new Set<string>();
    for (const value of values) {
      set.add(value);
    }
    return set;
  }
}
