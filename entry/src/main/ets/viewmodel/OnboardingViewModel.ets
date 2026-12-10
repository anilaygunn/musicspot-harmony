import { image } from '@kit.ImageKit';
import { ApiError } from '../core/net/ApiError';
import { IImageProcessor, ProcessedImage } from '../core/platform/ImageProcessor';
import { ImageDraft } from '../core/storage/ImageDraft';
import { IKeyValueStore, StoreKeys } from '../core/storage/KeyValueStore';
import { Debouncer } from '../core/util/Debouncer';
import { Logger } from '../core/util/Logger';
import { Strings } from '../core/util/Strings';
import { ArtistDto, SongDto } from '../model/Dto';
import { Artist, Song } from '../model/Song';
import { User, UsernameRule } from '../model/User';
import { MusicRepository } from '../repository/MusicRepository';
import { UserRepository } from '../repository/UserRepository';
import { AppRoute, AppState } from './AppState';

const MAX_FAVORITES: number = 3;
const SEARCH_DEBOUNCE_MS: number = 400;
const USERNAME_DEBOUNCE_MS: number = 600;
const DRAFT_DEBOUNCE_MS: number = 500;

@ObservedV2
export class OnboardingViewModel {
  @Trace currentStep: number = 1;

  @Trace displayName: string = '';
  @Trace username: string = '';
  @Trace bio: string = '';
  @Trace avatarPreview: image.PixelMap | null = null;
  private avatarJpeg: ArrayBuffer | null = null;

  @Trace artistSearchQuery: string = '';
  @Trace musicSearchQuery: string = '';
  @Trace artistResults: Artist[] = [];
  @Trace musicResults: Song[] = [];
  @Trace selectedArtists: Artist[] = [];
  @Trace selectedSongs: Song[] = [];
  @Trace isSearchingArtists: boolean = false;
  @Trace isSearchingMusic: boolean = false;

  @Trace isLoading: boolean = false;
  @Trace errorMessage: string | null = null;

  @Trace rejectedUsername: string | null = null;

  private users: UserRepository;
  private music: MusicRepository;
  private prefs: IKeyValueStore;
  private images: IImageProcessor;

  private artistSearch: Debouncer = new Debouncer();
  private musicSearch: Debouncer = new Debouncer();
  private usernameCheck: Debouncer = new Debouncer();
  private draftSave: Debouncer = new Debouncer();
  private avatarDraft: ImageDraft = new ImageDraft('onboarding_avatar.jpg');

  constructor(users: UserRepository, music: MusicRepository, prefs: IKeyValueStore,
              images: IImageProcessor) {
    this.users = users;
    this.music = music;
    this.prefs = prefs;
    this.images = images;
    this.restoreProgress();
  }

  async setPhoto(picked: image.PixelMap): Promise<void> {
    try {
      const processed: ProcessedImage = await this.images.avatar(picked);
      this.avatarJpeg = processed.jpeg;
      this.avatarPreview = processed.preview;
      this.avatarDraft.write(processed.jpeg);
    } catch (err) {
      Logger.warn(`avatar processing failed: ${err}`);
    }
  }

  get usernameIsValid(): boolean {
    return UsernameRule.isValid(this.username.trim());
  }

  get step1IsValid(): boolean {
    const trimmed: string = this.username.trim();
    return this.displayName.trim().length > 0
      && this.usernameIsValid
      && trimmed !== this.rejectedUsername;
  }

  setDisplayName(value: string): void {
    this.displayName = value;
    this.saveProgressSoon();
  }

  setBio(value: string): void {
    this.bio = value;
    this.saveProgressSoon();
  }

  sanitizeUsername(): void {
    const cleaned: string = UsernameRule.sanitized(this.username);
    if (cleaned !== this.username) {
      this.username = cleaned;
    }
    if (this.rejectedUsername !== null && cleaned !== this.rejectedUsername) {
      this.errorMessage = null;
    }
    this.checkUsernameAvailability();
    this.saveProgressSoon();
  }

  private checkUsernameAvailability(): void {
    const handle: string = this.username.trim();
    if (!this.usernameIsValid || handle === this.rejectedUsername) {
      this.usernameCheck.cancel();
      return;
    }
    this.usernameCheck.run(USERNAME_DEBOUNCE_MS, async (isCurrent: () => boolean) => {
      try {
        const results: User[] = await this.users.searchUsers(handle);
        if (!isCurrent() || handle !== this.username.trim()) {
          return;
        }
        if (results.some((user: User) => user.username.toLowerCase() === handle)) {
          this.rejectedUsername = handle;
          this.errorMessage = Strings.get($r('app.string.error_username_taken'));
        }
      } catch (err) {
      }
    });
  }

  goToStep(step: number): void {
    if (step > 1 && !this.step1IsValid) {
      this.currentStep = 1;
      return;
    }
    this.errorMessage = null;
    this.currentStep = step;
    this.saveProgress();
  }

  searchArtists(): void {
    const query: string = this.artistSearchQuery.trim();
    if (query.length === 0) {
      this.artistSearch.cancel();
      this.artistResults = [];
      this.isSearchingArtists = false;
      return;
    }
    this.isSearchingArtists = true;
    this.artistSearch.run(SEARCH_DEBOUNCE_MS, async (isCurrent: () => boolean) => {
      try {
        const results: Artist[] = await this.music.searchArtists(query);
        if (isCurrent()) {
          this.artistResults = results;
        }
      } catch (err) {
        if (isCurrent()) {
          this.errorMessage = ApiError.describe(err);
        }
      }
      if (isCurrent()) {
        this.isSearchingArtists = false;
      }
    });
  }

  toggleArtist(artist: Artist): void {
    const index: number = this.selectedArtists.findIndex((a: Artist) => a.id === artist.id);
    if (index >= 0) {
      this.selectedArtists.splice(index, 1);
    } else if (this.selectedArtists.length < MAX_FAVORITES) {
      this.selectedArtists.push(artist);
    }
  }

  searchMusic(): void {
    const query: string = this.musicSearchQuery.trim();
    if (query.length === 0) {
      this.musicSearch.cancel();
      this.musicResults = [];
      this.isSearchingMusic = false;
      return;
    }
    this.isSearchingMusic = true;
    this.musicSearch.run(SEARCH_DEBOUNCE_MS, async (isCurrent: () => boolean) => {
      try {
        const results: Song[] = await this.music.searchMusic(query);
        if (isCurrent()) {
          this.musicResults = results;
        }
      } catch (err) {
        if (isCurrent()) {
          this.errorMessage = ApiError.describe(err);
        }
      }
      if (isCurrent()) {
        this.isSearchingMusic = false;
      }
    });
  }

  toggleSong(song: Song): void {
    const index: number = this.selectedSongs.findIndex((s: Song) => s.id === song.id);
    if (index >= 0) {
      this.selectedSongs.splice(index, 1);
    } else if (this.selectedSongs.length < MAX_FAVORITES) {
      this.selectedSongs.push(song);
    }
  }

  async submitOnboarding(appState: AppState): Promise<void> {
    if (this.isLoading) {
      return;
    }
    if (!this.step1IsValid) {
      this.errorMessage = Strings.get($r('app.string.ob_pick_username'));
      this.currentStep = 1;
      return;
    }
    this.errorMessage = null;
    this.isLoading = true;
    try {
      const user: User = await this.users.submitOnboarding(
        this.displayName.trim(),
        this.username.trim(),
        this.bio.length === 0 ? undefined : this.bio,
        this.avatarJpeg ?? undefined,
        this.selectedArtists,
        this.selectedSongs);
      this.clearProgress();
      appState.currentUser = user;
      appState.currentRoute = AppRoute.Main;
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
      if (err instanceof ApiError && err.isUsernameTaken) {
        this.rejectedUsername = this.username.trim();
        this.currentStep = 1;
      }
    }
    this.isLoading = false;
  }

  private saveProgressSoon(): void {
    this.draftSave.run(DRAFT_DEBOUNCE_MS, () => {
      this.saveProgress();
    });
  }

  async saveProgress(): Promise<void> {
    await this.prefs.putAll([
      { key: StoreKeys.OB_STEP, value: this.currentStep },
      { key: StoreKeys.OB_NAME, value: this.displayName },
      { key: StoreKeys.OB_USERNAME, value: this.username },
      { key: StoreKeys.OB_BIO, value: this.bio },
      {
        key: StoreKeys.OB_ARTISTS,
        value: JSON.stringify(this.selectedArtists.map((a: Artist) => a.toDto()))
      },
      {
        key: StoreKeys.OB_SONGS,
        value: JSON.stringify(this.selectedSongs.map((s: Song) => s.toDto()))
      }
    ]);
  }

  private restoreProgress(): void {
    if (!this.prefs.has(StoreKeys.OB_STEP)) {
      return;
    }
    this.currentStep = Math.max(1, Math.min(4, this.prefs.getNumber(StoreKeys.OB_STEP, 1)));
    this.displayName = this.prefs.getString(StoreKeys.OB_NAME, '');
    this.username = this.prefs.getString(StoreKeys.OB_USERNAME, '');
    this.bio = this.prefs.getString(StoreKeys.OB_BIO, '');

    const artists: string = this.prefs.getString(StoreKeys.OB_ARTISTS, '');
    if (artists.length > 0) {
      try {
        this.selectedArtists = Artist.fromDtoList(JSON.parse(artists) as ArtistDto[]);
      } catch (err) {
        Logger.warn(`onboarding artists unreadable: ${err}`);
      }
    }
    const songs: string = this.prefs.getString(StoreKeys.OB_SONGS, '');
    if (songs.length > 0) {
      try {
        this.selectedSongs = Song.fromDtoList(JSON.parse(songs) as SongDto[]);
      } catch (err) {
        Logger.warn(`onboarding songs unreadable: ${err}`);
      }
    }

    this.restoreAvatarCache();

    if (this.currentStep > 1 && !this.step1IsValid) {
      this.currentStep = 1;
    }
  }

  private clearProgress(): void {
    this.draftSave.cancel();
    this.prefs.remove(StoreKeys.OB_STEP);
    this.prefs.remove(StoreKeys.OB_NAME);
    this.prefs.remove(StoreKeys.OB_USERNAME);
    this.prefs.remove(StoreKeys.OB_BIO);
    this.prefs.remove(StoreKeys.OB_ARTISTS);
    this.prefs.remove(StoreKeys.OB_SONGS);
    this.avatarDraft.clear();
  }

  private async restoreAvatarCache(): Promise<void> {
    const bytes: ArrayBuffer | null = this.avatarDraft.readBytes();
    if (bytes === null) {
      return;
    }
    this.avatarJpeg = bytes;
    this.avatarPreview = await this.avatarDraft.readPreview(bytes);
  }
}
