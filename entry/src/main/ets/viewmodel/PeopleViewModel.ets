import { AppEvent, EventSubscriptions } from '../core/events/EventBus';
import { ApiError } from '../core/net/ApiError';
import { Debouncer } from '../core/util/Debouncer';
import { Conversation } from '../model/Message';
import { FriendRequest, User } from '../model/User';
import { ConversationRepository } from '../repository/ConversationRepository';
import { FriendRepository } from '../repository/FriendRepository';
import { UserRepository } from '../repository/UserRepository';
import { AppState } from './AppState';

const SEARCH_DEBOUNCE_MS: number = 350;
const MIN_QUERY_LENGTH: number = 2;

/** Friends, incoming requests and user search. */
@ObservedV2
export class PeopleViewModel {
  @Trace friends: User[] = [];
  @Trace friendRequests: FriendRequest[] = [];
  @Trace searchQuery: string = '';
  @Trace searchResults: User[] = [];
  @Trace isLoadingFriends: boolean = false;
  @Trace isLoadingRequests: boolean = false;
  @Trace isSearching: boolean = false;
  @Trace errorMessage: string | null = null;

  private friendsApi: FriendRepository;
  private users: UserRepository;
  private conversations: ConversationRepository;
  private appState: AppState;

  private search$: Debouncer = new Debouncer();
  private subscriptions: EventSubscriptions = new EventSubscriptions();

  constructor(friendsApi: FriendRepository, users: UserRepository,
              conversations: ConversationRepository, appState: AppState) {
    this.friendsApi = friendsApi;
    this.users = users;
    this.conversations = conversations;
    this.appState = appState;

    // Reload whenever a friend action happens anywhere in the app — the profile
    // screen and the blocked-users list both change this list.
    this.subscriptions.add(AppEvent.FriendsDidChange, () => {
      this.loadFriends();
    });
    // A foreground push for a new request refreshes the list and the tab badge.
    this.subscriptions.add(AppEvent.FriendRequestDidArrive, () => {
      this.loadRequests();
    });
  }

  dispose(): void {
    this.search$.cancel();
    this.subscriptions.clear();
  }

  // MARK: - Load

  async loadFriends(): Promise<void> {
    this.isLoadingFriends = true;
    try {
      this.friends = await this.friendsApi.friends();
    } catch (err) {
      this.friends = [];
    }
    this.isLoadingFriends = false;
  }

  async loadRequests(): Promise<void> {
    this.isLoadingRequests = true;
    try {
      this.friendRequests = await this.friendsApi.requests();
    } catch (err) {
      this.friendRequests = [];
    }
    this.isLoadingRequests = false;
    this.appState.friendRequestCount = this.friendRequests.length;
  }

  // MARK: - Search

  search(): void {
    const query: string = this.searchQuery.trim();
    if (query.length < MIN_QUERY_LENGTH) {
      // Cancel the pending debounce too, or an in-flight search repopulates
      // the list right after the user cleared the field.
      this.search$.cancel();
      this.searchResults = [];
      this.isSearching = false;
      return;
    }
    this.search$.run(SEARCH_DEBOUNCE_MS, async (isCurrent: () => boolean) => {
      this.isSearching = true;
      let results: User[] = [];
      try {
        results = await this.users.searchUsers(query);
      } catch (err) {
        results = [];
      }
      this.isSearching = false;
      if (isCurrent()) {
        this.searchResults = results;
      }
    });
  }

  clearSearch(): void {
    this.search$.cancel();
    this.searchQuery = '';
    this.searchResults = [];
    this.isSearching = false;
  }

  // MARK: - Friend actions

  async sendRequest(userId: string): Promise<void> {
    try {
      await this.friendsApi.sendRequest(userId);
      // Only reflect it after the server confirms: otherwise a rejection
      // (already friends, blocked) would still show "request sent".
      const target: User | undefined = this.searchResults.find((u: User) => u.id === userId);
      if (target !== undefined) {
        target.friendStatus = 'request_sent';
      }
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
  }

  async acceptRequest(request: FriendRequest): Promise<void> {
    try {
      await this.friendsApi.acceptRequest(request.id);
      this.friendRequests = this.friendRequests.filter((r: FriendRequest) => r.id !== request.id);
      this.appState.friendRequestCount = this.friendRequests.length;
      if (!this.friends.some((u: User) => u.id === request.sender.id)) {
        const newFriend: User = request.sender;
        newFriend.friendStatus = 'friends';
        this.friends.unshift(newFriend);
      }
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
  }

  /** Declining removes the would-be friendship, so it is the same call. */
  async declineRequest(request: FriendRequest): Promise<void> {
    try {
      await this.friendsApi.removeFriend(request.sender.id);
    } catch (err) {
      // The row goes either way; a stale request is harmless.
    }
    this.friendRequests = this.friendRequests.filter((r: FriendRequest) => r.id !== request.id);
    this.appState.friendRequestCount = this.friendRequests.length;
  }

  async removeFriend(userId: string): Promise<void> {
    try {
      await this.friendsApi.removeFriend(userId);
    } catch (err) {
      return;
    }
    this.friends = this.friends.filter((u: User) => u.id !== userId);
  }

  startConversation(userId: string): Promise<Conversation> {
    return this.conversations.startConversation(userId);
  }
}
