import { image } from '@kit.ImageKit';
import { AppEvent, EventBus, EventPayload, EventSubscriptions } from '../core/events/EventBus';
import { ApiError } from '../core/net/ApiError';
import { IWebSocketService } from '../core/net/WebSocketService';
import { IHaptics } from '../core/platform/Haptics';
import { IImageProcessor, ProcessedImage } from '../core/platform/ImageProcessor';
import { GeoPoint, ILocationService } from '../core/platform/LocationService';
import { ImageDraft } from '../core/storage/ImageDraft';
import { IKeyValueStore, StoreKeys } from '../core/storage/KeyValueStore';
import { Debouncer, delay } from '../core/util/Debouncer';
import { Logger } from '../core/util/Logger';
import { Strings } from '../core/util/Strings';
import { Drop, MapUser } from '../model/Drop';
import { SongDto } from '../model/Dto';
import { Song } from '../model/Song';
import { User } from '../model/User';
import { DropRepository } from '../repository/DropRepository';
import { FriendRepository } from '../repository/FriendRepository';
import { LocationRepository } from '../repository/LocationRepository';
import { MusicRepository } from '../repository/MusicRepository';
import { UserRepository } from '../repository/UserRepository';

const SEARCH_DEBOUNCE_MS: number = 400;
/** How long after the last keystroke the note is written to disk. */
const DRAFT_DEBOUNCE_MS: number = 500;
const NEARBY_RADIUS_KM: number = 5;
const LOCATION_WAIT_MS: number = 2000;
const TRENDING_COUNT: number = 10;
/** Trending is "no query" plus a few popular genres, pooled and shuffled. */
const TRENDING_QUERIES: string[] = ['', 'pop', 'hip hop', 'dance', 'love'];

/** The map screen: nearby people, nearby drops, check-in and the drop flow. */
@ObservedV2
export class MapViewModel {
  @Trace nearbyUsers: MapUser[] = [];
  @Trace drops: Drop[] = [];
  @Trace friendUserIds: Set<string> = new Set<string>();
  @Trace selectedUser: MapUser | null = null;
  @Trace selectedDrop: Drop | null = null;
  @Trace showDropSheet: boolean = false;
  @Trace showUserSheet: boolean = false;
  @Trace showDropSongSheet: boolean = false;
  @Trace isLoading: boolean = false;
  @Trace errorMessage: string | null = null;

  // Drop flow
  @Trace dropSearchQuery: string = '';
  @Trace dropSearchResults: Song[] = [];
  @Trace dropSelectedSong: Song | null = null;
  @Trace dropNote: string = '';
  @Trace dropImagePreview: image.PixelMap | null = null;
  @Trace isDropping: boolean = false;
  @Trace isSearchingDrop: boolean = false;
  @Trace trendingTracks: Song[] = [];
  @Trace isLoadingTrending: boolean = false;
  @Trace lastCreatedDrop: Drop | null = null;
  private dropImageJpeg: ArrayBuffer | null = null;

  // Check-in
  @Trace isCheckedIn: boolean = false;
  @Trace isCheckingIn: boolean = false;
  @Trace showCheckInConsent: boolean = false;
  @Trace showCheckInError: boolean = false;
  @Trace checkInError: string | null = null;

  @Trace blockedUserIds: Set<string> = new Set<string>();

  private dropsApi: DropRepository;
  private music: MusicRepository;
  private friends: FriendRepository;
  private locationApi: LocationRepository;
  private users: UserRepository;
  private sockets: IWebSocketService;
  private locationService: ILocationService;
  private haptics: IHaptics;
  private images: IImageProcessor;
  private prefs: IKeyValueStore;

  private dropSearch: Debouncer = new Debouncer();
  /** Keeps the note off the disk on every keystroke. */
  private draftSave: Debouncer = new Debouncer();
  private photoDraft: ImageDraft = new ImageDraft('drop_draft.jpg');
  private subscriptions: EventSubscriptions = new EventSubscriptions();
  private hasStarted: boolean = false;

  constructor(dropsApi: DropRepository, music: MusicRepository, friends: FriendRepository,
              locationApi: LocationRepository, users: UserRepository, sockets: IWebSocketService,
              locationService: ILocationService, haptics: IHaptics, images: IImageProcessor,
              prefs: IKeyValueStore) {
    this.dropsApi = dropsApi;
    this.music = music;
    this.friends = friends;
    this.locationApi = locationApi;
    this.users = users;
    this.sockets = sockets;
    this.locationService = locationService;
    this.haptics = haptics;
    this.images = images;
    this.prefs = prefs;
    this.restoreDropDraft();
  }

  // MARK: - Lifecycle

  async onAppear(): Promise<void> {
    await this.locationService.requestPermission();
    this.locationService.start();
    if (this.hasStarted) {
      return;
    }
    this.hasStarted = true;
    this.sockets.connectToMap();
    this.observe();
    this.loadCheckInStatus();
    this.loadNearbyDrops();
    this.loadFriendIds();
  }

  /** The socket stays connected while the app runs; only observation stops. */
  onDisappear(): void {
    this.dropSearch.cancel();
    this.sockets.onNearbyUsers = undefined;
    this.sockets.onNewDrop = undefined;
    this.subscriptions.clear();
    this.hasStarted = false;
  }

  private observe(): void {
    this.sockets.onNearbyUsers = (users: MapUser[]) => this.mergeNearbyUsers(users);

    this.sockets.onNewDrop = (drop: Drop) => {
      if (this.blockedUserIds.has(drop.user.id)) {
        return;
      }
      if (!this.drops.some((d: Drop) => d.id === drop.id)) {
        this.drops.push(drop);
      }
    };

    this.subscriptions.add(AppEvent.UserDidBlock, (payload: EventPayload) => {
      const userId: string | undefined = payload.userId;
      if (userId === undefined) {
        return;
      }
      this.removeUserFromMap(userId);
    });

    this.subscriptions.add(AppEvent.UserDidUnblock, (payload: EventPayload) => {
      const userId: string | undefined = payload.userId;
      if (userId === undefined) {
        return;
      }
      this.blockedUserIds.delete(userId);
      // Reload so the unblocked user's pins reappear at once; the next
      // users_update tick restores their own pin, since merge no longer filters.
      this.loadNearbyDrops();
    });

    this.subscriptions.add(AppEvent.CurrentUserDidUpdate, (payload: EventPayload) => {
      const updated: User | undefined = payload.user;
      if (updated === undefined) {
        return;
      }
      // Patch the embedded user in own pins so the new avatar and name show
      // immediately, without a full reload.
      this.patchDropUser(updated);
    });
  }

  private removeUserFromMap(userId: string): void {
    this.blockedUserIds.add(userId);
    this.nearbyUsers = this.nearbyUsers.filter((u: MapUser) => u.user.id !== userId);
    this.drops = this.drops.filter((d: Drop) => d.user.id !== userId);
    if (this.selectedUser?.user.id === userId) {
      this.showUserSheet = false;
      this.selectedUser = null;
    }
    if (this.selectedDrop?.user.id === userId) {
      this.showDropSheet = false;
      this.selectedDrop = null;
    }
  }

  private patchDropUser(updated: User): void {
    for (let i = 0; i < this.drops.length; i++) {
      if (this.drops[i].user.id === updated.id) {
        this.drops[i] = this.drops[i].withUser(updated);
      }
    }
    const selected: Drop | null = this.selectedDrop;
    if (selected !== null && selected.user.id === updated.id) {
      this.selectedDrop = selected.withUser(updated);
    }
  }

  /**
   * Merges a snapshot with minimal array churn — replacing the whole array every
   * tick made the map rebuild every visible annotation. Both passes use a Map
   * lookup instead of a linear scan.
   */
  private mergeNearbyUsers(incoming: MapUser[]): void {
    const filtered: MapUser[] = incoming.filter((u: MapUser) => !this.blockedUserIds.has(u.user.id));
    const incomingById: Map<string, MapUser> = new Map<string, MapUser>();
    for (const user of filtered) {
      incomingById.set(user.id, user);
    }

    this.nearbyUsers = this.nearbyUsers.filter((u: MapUser) => incomingById.has(u.id));

    // Index after the removal, so the positions are still valid.
    const indexById: Map<string, number> = new Map<string, number>();
    for (let i = 0; i < this.nearbyUsers.length; i++) {
      indexById.set(this.nearbyUsers[i].id, i);
    }

    for (const fresh of filtered) {
      const index: number | undefined = indexById.get(fresh.id);
      if (index === undefined) {
        indexById.set(fresh.id, this.nearbyUsers.length);
        this.nearbyUsers.push(fresh);
        continue;
      }
      const existing: MapUser = this.nearbyUsers[index];
      this.nearbyUsers[index] = fresh;
      // When the avatar or name changed, patch this user's drop pins too.
      if (existing.user.profileImageURL !== fresh.user.profileImageURL
        || existing.user.displayName !== fresh.user.displayName) {
        this.patchDropUser(fresh.user);
      }
    }
  }

  // MARK: - Loading

  async loadFriendIds(): Promise<void> {
    try {
      const friends: User[] = await this.friends.friends();
      const ids: Set<string> = new Set<string>();
      for (const friend of friends) {
        ids.add(friend.id);
      }
      this.friendUserIds = ids;
    } catch (err) {
      // A secondary stat; the map works without it.
    }
  }

  async loadNearbyDrops(): Promise<void> {
    let point: GeoPoint | null = this.locationService.current();
    if (point === null) {
      // The first fix can lag the screen by a second or two.
      await delay(LOCATION_WAIT_MS);
      point = this.locationService.current();
    }
    if (point === null) {
      return;
    }
    let nearby: Drop[];
    try {
      nearby = await this.dropsApi.nearbyDrops(point.latitude, point.longitude, NEARBY_RADIUS_KM);
    } catch (err) {
      return;
    }

    // This response is the only source that always carries the latest avatar,
    // even for users who are not checked in and so absent from users_update.
    const freshById: Map<string, User> = new Map<string, User>();
    for (const drop of nearby) {
      if (!this.blockedUserIds.has(drop.user.id) && !freshById.has(drop.user.id)) {
        freshById.set(drop.user.id, drop.user);
      }
    }

    for (const drop of nearby) {
      if (this.blockedUserIds.has(drop.user.id)) {
        continue;
      }
      if (!this.drops.some((d: Drop) => d.id === drop.id)) {
        this.drops.push(drop);
      }
    }

    // Refresh the embedded user of existing drops, skipping the current ones
    // so nothing redraws for nothing.
    for (let i = 0; i < this.drops.length; i++) {
      const fresh: User | undefined = freshById.get(this.drops[i].user.id);
      if (fresh === undefined) {
        continue;
      }
      if (this.drops[i].user.profileImageURL === fresh.profileImageURL
        && this.drops[i].user.displayName === fresh.displayName) {
        continue;
      }
      this.drops[i] = this.drops[i].withUser(fresh);
    }
  }

  /** Pools several queries in parallel, then shows ten at random. */
  async loadTrendingTracks(): Promise<void> {
    if (this.trendingTracks.length > 0) {
      return;
    }
    this.isLoadingTrending = true;
    try {
      const batches: Song[][] = await Promise.all(
        TRENDING_QUERIES.map((query: string) => this.searchQuietly(query)));
      const seen: Set<string> = new Set<string>();
      const unique: Song[] = [];
      for (const batch of batches) {
        for (const song of batch) {
          if (!seen.has(song.id)) {
            seen.add(song.id);
            unique.push(song);
          }
        }
      }
      if (unique.length === 0) {
        this.errorMessage = Strings.get($r('app.string.error_songs_load_failed'));
      } else {
        this.trendingTracks = MapViewModel.shuffled(unique).slice(0, TRENDING_COUNT);
      }
    } finally {
      this.isLoadingTrending = false;
    }
  }

  private async searchQuietly(query: string): Promise<Song[]> {
    try {
      return await this.music.searchMusic(query, 'track');
    } catch (err) {
      return [];
    }
  }

  // MARK: - Drop flow

  /** The page picks or shoots the photo; this keeps the 1080 px version. */
  async setDropImage(picked: image.PixelMap): Promise<void> {
    try {
      const processed: ProcessedImage = await this.images.dropPhoto(picked);
      this.dropImageJpeg = processed.jpeg;
      this.dropImagePreview = processed.preview;
      this.photoDraft.write(processed.jpeg);
    } catch (err) {
      Logger.warn(`drop photo processing failed: ${err}`);
    }
  }

  /** Picking a song is worth persisting at once; a note can wait 500 ms. */
  selectSong(song: Song | null): void {
    this.dropSelectedSong = song;
    this.saveDropDraft();
  }

  setDropNote(note: string): void {
    this.dropNote = note;
    this.draftSave.run(DRAFT_DEBOUNCE_MS, () => {
      this.saveDropDraft();
    });
  }

  private async saveDropDraft(): Promise<void> {
    const song: Song | null = this.dropSelectedSong;
    await this.prefs.putAll([
      {
        key: StoreKeys.DROP_DRAFT_SONG,
        value: song === null ? '' : JSON.stringify(song.toDto())
      },
      { key: StoreKeys.DROP_DRAFT_NOTE, value: this.dropNote }
    ]);
  }

  /**
   * Brings back a drop that was being composed when the app went away. Opening
   * the sheet no longer wipes it — that is the point of keeping it.
   */
  private async restoreDropDraft(): Promise<void> {
    const raw: string = this.prefs.getString(StoreKeys.DROP_DRAFT_SONG, '');
    if (raw.length > 0) {
      try {
        this.dropSelectedSong = Song.fromDto(JSON.parse(raw) as SongDto);
      } catch (err) {
        Logger.warn(`drop draft song unreadable: ${err}`);
      }
    }
    this.dropNote = this.prefs.getString(StoreKeys.DROP_DRAFT_NOTE, '');
    const bytes: ArrayBuffer | null = this.photoDraft.readBytes();
    if (bytes !== null) {
      this.dropImageJpeg = bytes;
      this.dropImagePreview = await this.photoDraft.readPreview(bytes);
    }
  }

  private clearDropDraft(): void {
    this.draftSave.cancel();
    this.prefs.remove(StoreKeys.DROP_DRAFT_SONG);
    this.prefs.remove(StoreKeys.DROP_DRAFT_NOTE);
    this.photoDraft.clear();
  }

  searchForDrop(): void {
    const query: string = this.dropSearchQuery.trim();
    if (query.length === 0) {
      this.dropSearch.cancel();
      this.dropSearchResults = [];
      this.isSearchingDrop = false;
      return;
    }
    this.dropSearch.run(SEARCH_DEBOUNCE_MS, async (isCurrent: () => boolean) => {
      this.isSearchingDrop = true;
      try {
        const results: Song[] = await this.music.searchMusic(query, 'track');
        if (isCurrent()) {
          this.dropSearchResults = results;
        }
      } catch (err) {
        this.errorMessage = ApiError.describe(err);
      }
      this.isSearchingDrop = false;
    });
  }

  async dropSong(): Promise<void> {
    const song: Song | null = this.dropSelectedSong;
    const point: GeoPoint | null = this.locationService.current();
    if (song === null || point === null) {
      this.errorMessage = Strings.get($r('app.string.error_location_unavailable'));
      return;
    }
    if (this.isDropping) {
      return;
    }
    this.isDropping = true;
    this.errorMessage = null;
    try {
      const drop: Drop = await this.dropsApi.createDrop(
        song.id,
        this.dropNote.length === 0 ? undefined : this.dropNote,
        point.latitude,
        point.longitude,
        this.dropImageJpeg ?? undefined);
      this.drops.push(drop);
      this.lastCreatedDrop = drop;
      this.showDropSongSheet = false;
      this.resetDropFlow();
      this.haptics.success();
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.isDropping = false;
  }

  clearDropSearch(): void {
    this.dropSearch.cancel();
    this.dropSearchQuery = '';
    this.dropSearchResults = [];
    this.isSearchingDrop = false;
  }

  /** Drops just the photo, keeping the chosen song and note. */
  clearDropImage(): void {
    this.dropImageJpeg = null;
    this.dropImagePreview = null;
    this.photoDraft.clear();
  }

  /** Called once the drop has been made; also forgets the saved draft. */
  resetDropFlow(): void {
    this.clearDropSearch();
    this.dropSelectedSong = null;
    this.dropNote = '';
    this.dropImageJpeg = null;
    this.dropImagePreview = null;
    this.errorMessage = null;
    this.clearDropDraft();
  }

  /** Back from the confirm screen — only the selection and the error go. */
  deselectSong(): void {
    this.dropSelectedSong = null;
    this.errorMessage = null;
    this.saveDropDraft();
  }

  // MARK: - Check-in

  /**
   * Check-in is never restored automatically: the user must check in again each
   * session (App Store guideline 5.1.2(i), and the same promise is kept here).
   * A check-in left over from a previous session is cancelled on the server so
   * no location is shared without a fresh, deliberate action.
   */
  async loadCheckInStatus(): Promise<void> {
    try {
      if (await this.locationApi.isCheckedIn()) {
        await this.locationApi.checkOut();
      }
    } catch (err) {
      // Nothing to do: the local state below is the safe one either way.
    }
    this.isCheckedIn = false;
    this.sockets.isLocationSharingEnabled = false;
  }

  requestCheckIn(): void {
    if (this.prefs.getBool(StoreKeys.HAS_SHOWN_CHECKIN_CONSENT, false)) {
      this.performCheckIn();
    } else {
      this.showCheckInConsent = true;
    }
  }

  confirmCheckIn(): void {
    this.prefs.put(StoreKeys.HAS_SHOWN_CHECKIN_CONSENT, true);
    this.performCheckIn();
  }

  private async performCheckIn(): Promise<void> {
    const point: GeoPoint | null = this.locationService.current();
    if (point === null) {
      this.failCheckIn(Strings.get($r('app.string.error_location_unavailable')));
      return;
    }
    this.isCheckingIn = true;
    try {
      await this.locationApi.checkIn(point.latitude, point.longitude);
      this.isCheckedIn = true;
      this.sockets.isLocationSharingEnabled = true;
    } catch (err) {
      this.failCheckIn(ApiError.describe(err));
    }
    this.isCheckingIn = false;
  }

  async checkOut(): Promise<void> {
    try {
      await this.locationApi.checkOut();
      this.isCheckedIn = false;
      this.sockets.isLocationSharingEnabled = false;
    } catch (err) {
      this.failCheckIn(ApiError.describe(err));
    }
  }

  /** iOS kept these two in sync with a didSet; ArkTS has no property observer. */
  private failCheckIn(message: string): void {
    this.checkInError = message;
    this.showCheckInError = true;
  }

  dismissCheckInError(): void {
    this.checkInError = null;
    this.showCheckInError = false;
  }

  // MARK: - People on the map

  async blockUser(userId: string): Promise<void> {
    try {
      await this.users.blockUser(userId);
    } catch (err) {
      // iOS ignored the failure here too: the local hide is what the user asked for.
    }
    this.removeUserFromMap(userId);
    this.showUserSheet = false;
    EventBus.emit(AppEvent.UserDidBlock, { userId: userId });
  }

  selectUser(user: MapUser): void {
    this.selectedUser = user;
    this.showUserSheet = true;
  }

  selectDrop(drop: Drop): void {
    this.selectedDrop = drop;
    this.showDropSheet = true;
  }

  async sendFriendRequest(userId: string): Promise<void> {
    try {
      await this.friends.sendRequest(userId);
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
  }

  userCoordinate(): GeoPoint | null {
    return this.locationService.current();
  }

  // MARK: - Helpers

  private static shuffled(songs: Song[]): Song[] {
    const copy: Song[] = songs.slice();
    for (let i = copy.length - 1; i > 0; i--) {
      const j: number = Math.floor(Math.random() * (i + 1));
      const tmp: Song = copy[i];
      copy[i] = copy[j];
      copy[j] = tmp;
    }
    return copy;
  }
}
