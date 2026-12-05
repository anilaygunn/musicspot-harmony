import { image } from '@kit.ImageKit';
import { AppEvent, EventBus } from '../core/events/EventBus';
import { ApiError } from '../core/net/ApiError';
import { IImageProcessor, ProcessedImage } from '../core/platform/ImageProcessor';
import { IKeyValueStore, StoreKeys } from '../core/storage/KeyValueStore';
import { delay, Debouncer } from '../core/util/Debouncer';
import { Logger } from '../core/util/Logger';
import { Strings } from '../core/util/Strings';
import { Drop } from '../model/Drop';
import { MusicTasteDto } from '../model/Dto';
import { Conversation } from '../model/Message';
import { Artist, Song } from '../model/Song';
import { FriendRequest, MusicTasteItem, User, UsernameRule } from '../model/User';
import { ConversationRepository } from '../repository/ConversationRepository';
import { FriendRepository } from '../repository/FriendRepository';
import { MusicRepository } from '../repository/MusicRepository';
import { UserProfile, UserRepository } from '../repository/UserRepository';

const MAX_FAVORITES: number = 3;
const SEARCH_DEBOUNCE_MS: number = 350;
/** The PATCH response can race the write; one retry is enough in practice. */
const VERIFY_ATTEMPTS: number = 2;
const VERIFY_RETRY_MS: number = 700;

/** Own profile and other people's, plus the edit sheet and the taste editor. */
@ObservedV2
export class ProfileViewModel {
  @Trace user: User | null = null;
  @Trace drops: Drop[] = [];
  @Trace isLoading: boolean = false;
  @Trace errorMessage: string | null = null;
  @Trace isOwnProfile: boolean = true;
  @Trace friendRequests: FriendRequest[] = [];
  @Trace isBlocked: boolean = false;
  @Trace isBlockLoading: boolean = false;

  // Edit profile
  @Trace editDisplayName: string = '';
  @Trace editUsername: string = '';
  @Trace editBio: string = '';
  @Trace editImagePreview: image.PixelMap | null = null;
  @Trace isSavingProfile: boolean = false;
  @Trace profileSaved: boolean = false;
  private editImageJpeg: ArrayBuffer | null = null;

  // Music taste editor
  @Trace editArtists: Artist[] = [];
  @Trace editTracks: Song[] = [];
  @Trace editedMusicTaste: boolean = false;
  @Trace artistSearchQuery: string = '';
  @Trace trackSearchQuery: string = '';
  @Trace artistSearchResults: Artist[] = [];
  @Trace trackSearchResults: Song[] = [];
  @Trace isSearchingArtists: boolean = false;
  @Trace isSearchingTracks: boolean = false;

  private users: UserRepository;
  private friends: FriendRepository;
  private conversations: ConversationRepository;
  private music: MusicRepository;
  private prefs: IKeyValueStore;
  private images: IImageProcessor;

  private artistSearch: Debouncer = new Debouncer();
  private trackSearch: Debouncer = new Debouncer();

  constructor(users: UserRepository, friends: FriendRepository,
              conversations: ConversationRepository, music: MusicRepository,
              prefs: IKeyValueStore, images: IImageProcessor) {
    this.users = users;
    this.friends = friends;
    this.conversations = conversations;
    this.music = music;
    this.prefs = prefs;
    this.images = images;
  }

  // MARK: - Load

  /**
   * @param preserveMusicTastes keeps the in-memory tastes even if the server
   * answers with different data — pass true right after a taste save, so the
   * user's edits are not overwritten by a merged or stale response.
   */
  async loadOwnProfile(preserveMusicTastes: boolean = false): Promise<void> {
    this.isLoading = true;
    this.isOwnProfile = true;
    try {
      // Both start together. /me carries no friend_count, so it is derived from
      // the friends list; a failure there falls back to the last known value
      // rather than showing an error for a secondary stat.
      const profilePromise: Promise<UserProfile> = this.users.myProfile();
      const friendsPromise: Promise<User[]> = this.friendsQuietly();
      const profile: UserProfile = await profilePromise;
      const friends: User[] = await friendsPromise;

      const fetched: User = profile.user;
      this.user = new User({
        id: fetched.id,
        email: fetched.email,
        displayName: fetched.displayName,
        username: fetched.username,
        bio: fetched.bio,
        profileImageURL: fetched.profileImageURL,
        friendCount: friends.length,
        dropCount: fetched.dropCount,
        friendStatus: fetched.friendStatus,
        musicTastes: this.resolveLoadedTastes(fetched, preserveMusicTastes)
      });
      this.drops = profile.drops;
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isLoading = false;
  }

  /**
   * preserve → keep what the caller already applied; a non-empty server value
   * wins and refreshes the cache; otherwise fall back to memory, then cache.
   * An empty array is treated as absent: the server returns music_tastes:[]
   * transiently and that must not shadow the cache.
   */
  private resolveLoadedTastes(fetched: User, preserve: boolean): MusicTasteItem[] | undefined {
    if (preserve) {
      return this.user?.musicTastes;
    }
    const fromServer: MusicTasteItem[] | undefined = fetched.musicTastes;
    if (fromServer !== undefined && fromServer.length > 0) {
      this.cacheTastes(fromServer, fetched.id);
      return fromServer;
    }
    const inMemory: MusicTasteItem[] | undefined = this.user?.musicTastes;
    if (inMemory !== undefined && inMemory.length > 0) {
      return inMemory;
    }
    return this.cachedTastes(fetched.id);
  }

  async loadProfile(userId: string, currentUserId: string): Promise<void> {
    this.isLoading = true;
    this.isOwnProfile = userId === currentUserId;
    try {
      const profile: UserProfile = await this.users.profile(userId);
      this.user = profile.user;
      this.drops = profile.drops;
      this.isBlocked = profile.isBlocked;
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isLoading = false;
  }

  async loadFriendRequests(): Promise<void> {
    try {
      this.friendRequests = await this.friends.requests();
    } catch (err) {
      // friend_count already came from /me; this list is extra.
    }
  }

  private async friendsQuietly(): Promise<User[]> {
    try {
      return await this.friends.friends();
    } catch (err) {
      return [];
    }
  }

  // MARK: - Friend actions

  async addFriend(): Promise<void> {
    const target: User | null = this.user;
    if (target === null) {
      return;
    }
    try {
      await this.friends.sendRequest(target.id);
      target.friendStatus = 'request_sent';
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
  }

  async removeFriend(): Promise<void> {
    const target: User | null = this.user;
    if (target === null) {
      return;
    }
    try {
      await this.friends.removeFriend(target.id);
      target.friendStatus = undefined;
      target.friendCount = Math.max(0, target.friendCount - 1);
      EventBus.emit(AppEvent.FriendsDidChange);
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
  }

  /** Optimistic: the row goes at once and comes back to its place on failure. */
  async acceptFriendRequest(requestId: string): Promise<void> {
    const index: number = this.friendRequests.findIndex((r: FriendRequest) => r.id === requestId);
    if (index < 0) {
      return;
    }
    const removed: FriendRequest = this.friendRequests[index];
    this.friendRequests.splice(index, 1);
    try {
      await this.friends.acceptRequest(requestId);
      const target: User | null = this.user;
      if (target !== null) {
        target.friendCount += 1;
      }
      EventBus.emit(AppEvent.FriendsDidChange);
    } catch (err) {
      this.friendRequests.splice(index, 0, removed);
      this.errorMessage = ApiError.describe(err);
    }
  }

  // MARK: - Block

  async blockUser(): Promise<void> {
    const target: User | null = this.user;
    if (target === null) {
      return;
    }
    this.isBlockLoading = true;
    try {
      await this.users.blockUser(target.id);
      this.isBlocked = true;
      const wasFriend: boolean = target.friendStatus === 'friends';
      target.friendStatus = undefined;
      if (wasFriend) {
        target.friendCount = Math.max(0, target.friendCount - 1);
      }
      // The user object travels with the event so AppState can list them
      // without another round-trip.
      EventBus.emit(AppEvent.UserDidBlock, { userId: target.id, user: target });
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isBlockLoading = false;
  }

  async unblockUser(): Promise<void> {
    const target: User | null = this.user;
    if (target === null) {
      return;
    }
    this.isBlockLoading = true;
    try {
      await this.users.unblockUser(target.id);
      this.isBlocked = false;
      EventBus.emit(AppEvent.UserDidUnblock, { userId: target.id });
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isBlockLoading = false;
  }

  startConversation(userId: string): Promise<Conversation> {
    return this.conversations.startConversation(userId);
  }

  // MARK: - Edit

  prepareEdit(): void {
    const current: User | null = this.user;
    this.editDisplayName = current?.displayName ?? '';
    this.editUsername = current?.username ?? '';
    this.editBio = current?.bio ?? '';
    this.editImageJpeg = null;
    this.editImagePreview = null;
    this.editArtists = current?.favoriteArtists ?? [];
    this.editTracks = current?.favoriteTracks ?? [];
    this.editedMusicTaste = false;
    this.artistSearchQuery = '';
    this.trackSearchQuery = '';
    this.artistSearchResults = [];
    this.trackSearchResults = [];
    this.errorMessage = null;
    this.profileSaved = false;
  }

  /** The photo editor hands back the final image. */
  async applyEditedPhoto(edited: image.PixelMap): Promise<void> {
    try {
      const processed: ProcessedImage = await this.images.avatar(edited);
      this.editImageJpeg = processed.jpeg;
      this.editImagePreview = processed.preview;
    } catch (err) {
      Logger.warn(`avatar processing failed: ${err}`);
    }
  }

  async saveProfile(): Promise<void> {
    if (this.isSavingProfile) {
      return;
    }
    const trimmedName: string = this.editDisplayName.trim();
    const trimmedUsername: string = this.editUsername.trim();

    // A profile can never end up without a valid identity.
    if (trimmedName.length === 0) {
      this.errorMessage = Strings.get($r('app.string.ob_display_name_required'));
      return;
    }
    if (!UsernameRule.isValid(trimmedUsername)) {
      this.errorMessage = trimmedUsername.length === 0
        ? Strings.get($r('app.string.ob_username_required'))
        : Strings.get($r('app.string.ob_username_rule'));
      return;
    }

    // PATCH only what changed: re-sending an unchanged username trips the
    // server's uniqueness check against the user's own handle, which made
    // every profile save fail.
    const current: User | null = this.user;
    const nameChanged: boolean = trimmedName !== (current?.displayName ?? '');
    const usernameChanged: boolean = trimmedUsername !== (current?.username ?? '');
    const bioChanged: boolean = this.editBio !== (current?.bio ?? '');

    if (!nameChanged && !usernameChanged && !bioChanged
      && this.editImageJpeg === null && !this.editedMusicTaste) {
      // Nothing to send; dismiss without a round-trip.
      this.errorMessage = null;
      return;
    }

    this.isSavingProfile = true;
    this.errorMessage = null;
    try {
      const updated: User | null = await this.users.updateProfile(
        nameChanged ? trimmedName : undefined,
        usernameChanged ? trimmedUsername : undefined,
        bioChanged ? this.editBio : undefined,
        this.editImageJpeg ?? undefined,
        this.editedMusicTaste ? this.editArtists : undefined,
        this.editedMusicTaste ? this.editTracks : undefined);

      // A 200 from this backend does not prove persistence (responses have been
      // seen echoing pre-update values). Identity changes are verified against a
      // fresh /me and fail honestly instead of showing a save that will revert.
      if ((nameChanged || usernameChanged)
        && !await this.verifyIdentity(trimmedName, trimmedUsername, nameChanged, usernameChanged)) {
        this.errorMessage = Strings.get($r('app.string.error_changes_not_saved'));
        this.isSavingProfile = false;
        return;
      }

      // The PATCH response is unreliable: it can echo the old username and
      // always returns music_tastes as []. What was just sent is the truth —
      // only the server-generated avatar URL is taken from the response.
      this.user = new User({
        id: current?.id ?? updated?.id ?? '',
        email: current?.email ?? updated?.email,
        displayName: trimmedName,
        username: trimmedUsername,
        bio: this.editBio.length === 0 ? undefined : this.editBio,
        profileImageURL: updated?.profileImageURL ?? current?.profileImageURL,
        friendCount: current?.friendCount ?? 0,
        dropCount: current?.dropCount ?? 0,
        friendStatus: current?.friendStatus,
        musicTastes: this.editedMusicTaste ? this.tastesFromEditState() : current?.musicTastes
      });
      this.profileSaved = true;
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isSavingProfile = false;
  }

  private async verifyIdentity(name: string, username: string,
                               nameChanged: boolean, usernameChanged: boolean): Promise<boolean> {
    for (let attempt = 0; attempt < VERIFY_ATTEMPTS; attempt++) {
      if (attempt > 0) {
        await delay(VERIFY_RETRY_MS);
      }
      let fresh: User;
      try {
        fresh = await this.users.myUser();
      } catch (err) {
        // The verification fetch itself failed (network) — trust the 200.
        return true;
      }
      const ok: boolean = (!usernameChanged || fresh.username === username)
        && (!nameChanged || fresh.displayName === name);
      if (ok) {
        return true;
      }
    }
    return false;
  }

  // MARK: - Music taste only

  async saveMusicTaste(): Promise<void> {
    if (this.isSavingProfile) {
      return;
    }
    this.isSavingProfile = true;
    this.errorMessage = null;
    const current: User | null = this.user;
    try {
      // The tastes travel with the current display name so the server gets an
      // identity field alongside them. The username is deliberately not
      // re-sent: an unchanged handle trips the uniqueness check.
      const displayName: string | undefined =
        current !== null && current.displayName.length > 0 ? current.displayName : undefined;
      await this.users.updateProfile(displayName, undefined, current?.bio, undefined,
        this.editArtists, this.editTracks);

      // The local edit state is always the truth after a successful save: the
      // server merges music_tastes instead of replacing them, so reading its
      // answer back would restore entries the user just removed.
      const resolved: MusicTasteItem[] | undefined = this.tastesFromEditState();
      if (current !== null) {
        // Patch only the tastes, so a PATCH response that omits friendCount or
        // dropCount cannot clobber them.
        current.musicTastes = resolved;
        if (resolved !== undefined && resolved.length > 0) {
          this.cacheTastes(resolved, current.id);
        } else {
          this.prefs.remove(StoreKeys.musicTastes(current.id));
        }
      }
      this.profileSaved = true;
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isSavingProfile = false;
  }

  /** undefined when the user cleared everything on purpose. */
  private tastesFromEditState(): MusicTasteItem[] | undefined {
    if (this.editArtists.length === 0 && this.editTracks.length === 0) {
      return undefined;
    }
    const items: MusicTasteItem[] = this.editArtists.map((artist: Artist) =>
      new MusicTasteItem('artist', artist.id, artist.name, artist.imageURL, undefined));
    for (const song of this.editTracks) {
      items.push(new MusicTasteItem(song.type, song.id, song.title, song.albumArtURL,
        song.artistName.length === 0 ? undefined : song.artistName));
    }
    return items;
  }

  // MARK: - Taste cache (survives a restart even when /me omits the tastes)

  private cacheTastes(tastes: MusicTasteItem[], userId: string): void {
    const dtos: MusicTasteDto[] = tastes.map((item: MusicTasteItem) => item.toDto());
    this.prefs.put(StoreKeys.musicTastes(userId), JSON.stringify(dtos));
  }

  private cachedTastes(userId: string): MusicTasteItem[] | undefined {
    const raw: string = this.prefs.getString(StoreKeys.musicTastes(userId), '');
    if (raw.length === 0) {
      return undefined;
    }
    try {
      const items: MusicTasteItem[] = MusicTasteItem.fromDtoList(JSON.parse(raw) as MusicTasteDto[]);
      return items.length > 0 ? items : undefined;
    } catch (err) {
      Logger.warn(`taste cache unreadable: ${err}`);
      return undefined;
    }
  }

  // MARK: - Search inside the taste editor

  searchArtistsForEdit(): void {
    const query: string = this.artistSearchQuery.trim();
    if (query.length === 0) {
      this.artistSearch.cancel();
      this.artistSearchResults = [];
      this.isSearchingArtists = false;
      return;
    }
    this.artistSearch.run(SEARCH_DEBOUNCE_MS, async (isCurrent: () => boolean) => {
      this.isSearchingArtists = true;
      let results: Artist[] = [];
      try {
        results = await this.music.searchArtists(query);
      } catch (err) {
        results = [];
      }
      if (isCurrent()) {
        this.artistSearchResults = results;
      }
      this.isSearchingArtists = false;
    });
  }

  searchTracksForEdit(): void {
    const query: string = this.trackSearchQuery.trim();
    if (query.length === 0) {
      this.trackSearch.cancel();
      this.trackSearchResults = [];
      this.isSearchingTracks = false;
      return;
    }
    this.trackSearch.run(SEARCH_DEBOUNCE_MS, async (isCurrent: () => boolean) => {
      this.isSearchingTracks = true;
      let results: Song[] = [];
      try {
        results = await this.music.searchMusic(query, 'track');
      } catch (err) {
        results = [];
      }
      if (isCurrent()) {
        this.trackSearchResults = results;
      }
      this.isSearchingTracks = false;
    });
  }

  addEditArtist(artist: Artist): void {
    // Same three-favorite cap as onboarding.
    if (this.editArtists.length >= MAX_FAVORITES
      || this.editArtists.some((a: Artist) => a.id === artist.id)) {
      return;
    }
    this.editArtists.push(artist);
    this.editedMusicTaste = true;
    this.artistSearchQuery = '';
    this.artistSearchResults = [];
  }

  removeEditArtist(id: string): void {
    this.editArtists = this.editArtists.filter((a: Artist) => a.id !== id);
    this.editedMusicTaste = true;
  }

  addEditTrack(track: Song): void {
    if (this.editTracks.length >= MAX_FAVORITES
      || this.editTracks.some((s: Song) => s.id === track.id)) {
      return;
    }
    this.editTracks.push(track);
    this.editedMusicTaste = true;
    this.trackSearchQuery = '';
    this.trackSearchResults = [];
  }

  removeEditTrack(id: string): void {
    this.editTracks = this.editTracks.filter((s: Song) => s.id !== id);
    this.editedMusicTaste = true;
  }

  dispose(): void {
    this.artistSearch.cancel();
    this.trackSearch.cancel();
  }
}
