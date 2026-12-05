import { util } from '@kit.ArkTS';
import { AppEvent, EventPayload, EventSubscriptions } from '../core/events/EventBus';
import { ApiError } from '../core/net/ApiError';
import { IHaptics } from '../core/platform/Haptics';
import { Comment, Drop, FeedPage } from '../model/Drop';
import { Conversation } from '../model/Message';
import { User } from '../model/User';
import { ConversationRepository } from '../repository/ConversationRepository';
import { DropRepository } from '../repository/DropRepository';
import { FriendRepository } from '../repository/FriendRepository';

/** The friends feed, plus the drop detail sheet it opens. */
@ObservedV2
export class FeedViewModel {
  @Trace drops: Drop[] = [];
  @Trace isLoading: boolean = false;
  @Trace isLoadingMore: boolean = false;
  @Trace errorMessage: string | null = null;
  @Trace hasMore: boolean = true;
  @Trace selectedDrop: Drop | null = null;
  @Trace showDropDetail: boolean = false;

  // Detail / comments
  @Trace detailComments: Comment[] = [];
  @Trace isLoadingDetailComments: boolean = false;
  @Trace isPostingComment: boolean = false;
  /** Set on OBJECTIONABLE_CONTENT so the page can put the text back in the box. */
  @Trace commentDraftToRestore: string | null = null;

  private dropsApi: DropRepository;
  private friends: FriendRepository;
  private conversations: ConversationRepository;
  private haptics: IHaptics;

  private currentPage: number = 1;
  private subscriptions: EventSubscriptions = new EventSubscriptions();

  constructor(dropsApi: DropRepository, friends: FriendRepository,
              conversations: ConversationRepository, haptics: IHaptics) {
    this.dropsApi = dropsApi;
    this.friends = friends;
    this.conversations = conversations;
    this.haptics = haptics;

    this.subscriptions.add(AppEvent.UserDidUnblock, () => {
      this.loadFeed();
    });
    this.subscriptions.add(AppEvent.CurrentUserDidUpdate, (payload: EventPayload) => {
      const updated: User | undefined = payload.user;
      if (updated === undefined) {
        return;
      }
      for (let i = 0; i < this.drops.length; i++) {
        if (this.drops[i].user.id === updated.id) {
          this.drops[i] = this.drops[i].withUser(updated);
        }
      }
      const selected: Drop | null = this.selectedDrop;
      if (selected !== null && selected.user.id === updated.id) {
        this.selectedDrop = selected.withUser(updated);
      }
    });
  }

  dispose(): void {
    this.subscriptions.clear();
  }

  // MARK: - Load

  async loadFeed(): Promise<void> {
    if (this.isLoading) {
      return;
    }
    this.isLoading = true;
    this.errorMessage = null;
    this.currentPage = 1;
    try {
      const page: FeedPage = await this.dropsApi.feed(1);
      this.drops = page.drops;
      this.hasMore = page.hasMore;
      this.currentPage = 1;
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isLoading = false;
  }

  async loadMore(): Promise<void> {
    if (this.isLoadingMore || !this.hasMore) {
      return;
    }
    this.isLoadingMore = true;
    const nextPage: number = this.currentPage + 1;
    try {
      const page: FeedPage = await this.dropsApi.feed(nextPage);
      this.drops = this.drops.concat(page.drops);
      this.hasMore = page.hasMore;
      this.currentPage = nextPage;
    } catch (err) {
      // Silent: the list the user already has stays usable.
    }
    this.isLoadingMore = false;
  }

  // MARK: - Like (optimistic)

  async toggleLike(drop: Drop): Promise<void> {
    const target: Drop | undefined = this.drops.find((d: Drop) => d.id === drop.id);
    if (target === undefined) {
      return;
    }
    const wasLiked: boolean = target.isLiked;
    this.applyLike(drop.id, !wasLiked, wasLiked ? -1 : 1);
    this.haptics.light();

    try {
      if (wasLiked) {
        await this.dropsApi.unlike(drop.id);
      } else {
        await this.dropsApi.like(drop.id);
      }
    } catch (err) {
      // Roll back by id, not by index: a concurrent loadFeed may have replaced
      // the array since the optimistic update above.
      this.applyLike(drop.id, wasLiked, wasLiked ? 1 : -1);
    }
  }

  private applyLike(dropId: string, isLiked: boolean, delta: number): void {
    const target: Drop | undefined = this.drops.find((d: Drop) => d.id === dropId);
    if (target !== undefined) {
      target.isLiked = isLiked;
      target.likeCount += delta;
    }
    const selected: Drop | null = this.selectedDrop;
    if (selected !== null && selected.id === dropId && selected !== target) {
      selected.isLiked = isLiked;
      selected.likeCount += delta;
    }
  }

  // MARK: - Detail

  openDetail(drop: Drop): void {
    this.selectedDrop = drop;
    this.detailComments = [];
    this.showDropDetail = true;
  }

  async loadDetailComments(): Promise<void> {
    const dropId: string | undefined = this.selectedDrop?.id;
    if (dropId === undefined) {
      return;
    }
    this.isLoadingDetailComments = true;
    try {
      this.detailComments = await this.dropsApi.comments(dropId);
    } catch (err) {
      // The sheet still shows the drop itself.
    }
    this.isLoadingDetailComments = false;
  }

  // MARK: - Comment (optimistic)

  async postComment(text: string, currentUser: User): Promise<void> {
    const dropId: string | undefined = this.selectedDrop?.id;
    if (dropId === undefined) {
      return;
    }
    // The temp_ prefix is what Comment.isPending reads.
    const tempId: string = `temp_${util.generateRandomUUID(true)}`;
    this.detailComments.push(new Comment(tempId, currentUser, text, Date.now()));
    this.incrementCommentCount(dropId, 1);
    this.isPostingComment = true;

    try {
      const real: Comment = await this.dropsApi.postComment(dropId, text);
      const index: number = this.detailComments.findIndex((c: Comment) => c.id === tempId);
      if (index >= 0) {
        this.detailComments[index] = real;
      }
    } catch (err) {
      this.detailComments = this.detailComments.filter((c: Comment) => c.id !== tempId);
      this.incrementCommentCount(dropId, -1);
      this.errorMessage = ApiError.describe(err);
      // Give the text back so the user can rewrite it.
      if (err instanceof ApiError && err.isObjectionableContent) {
        this.commentDraftToRestore = text;
      }
    }
    this.isPostingComment = false;
  }

  private incrementCommentCount(dropId: string, delta: number): void {
    const target: Drop | undefined = this.drops.find((d: Drop) => d.id === dropId);
    if (target !== undefined) {
      target.commentCount += delta;
    }
    const selected: Drop | null = this.selectedDrop;
    if (selected !== null && selected.id === dropId && selected !== target) {
      selected.commentCount += delta;
    }
  }

  // MARK: - Social actions from the detail sheet

  async sendFriendRequest(userId: string): Promise<void> {
    try {
      await this.friends.sendRequest(userId);
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
  }

  startConversation(userId: string): Promise<Conversation> {
    return this.conversations.startConversation(userId);
  }
}
