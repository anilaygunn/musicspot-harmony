import { font } from '@kit.ArkUI';
import { http } from '@kit.NetworkKit';
import { AppEvent, EventBus, EventPayload } from '../../core/events/EventBus';
import { ApiError, ApiErrorKind } from '../../core/net/ApiError';
import { IKeyValueStore, StoreEntry, StoreKeys } from '../../core/storage/KeyValueStore';
import { ISecureStore, SecureKeys } from '../../core/storage/SecureStore';
import { FormPart, IHttpClient } from '../../core/net/HttpClient';
import { IHaptics } from '../../core/platform/Haptics';
import { Container, Di } from '../../di/Container';
import { UserProfile } from '../../repository/UserRepository';
import { AppState } from '../../viewmodel/AppState';
import { FeedViewModel } from '../../viewmodel/FeedViewModel';
import { MessagesViewModel } from '../../viewmodel/MessagesViewModel';
import { DateUtil } from '../../core/util/DateUtil';
import { Logger } from '../../core/util/Logger';
import { Strings } from '../../core/util/Strings';
import { Drop, FeedPage } from '../../model/Drop';
import { Conversation } from '../../model/Message';
import { DropDto, UserDto } from '../../model/Dto';
import { Artist, Song } from '../../model/Song';
import { User, UsernameRule } from '../../model/User';

const BENCH_RUNS: string = 'bench.runs';

/**
 * Test bench for the core layer — not part of the MusicSpot UI.
 *
 * No longer the entry page: view/pages/Index routes the real screens now. To
 * open this instead, point EntryAbility's loadContent at 'view/pages/DevBench'.
 */
@Entry
@ComponentV2
struct DevBench {
  @Local log: string = '';

  private di: Container = Di.get();
  private secure: ISecureStore = this.di.secure;
  private store: IKeyValueStore = this.di.prefs;
  private tokens: number[] = [];

  aboutToAppear(): void {
    const sora: font.FontOptions = {
      familyName: 'Sora',
      familySrc: $rawfile('fonts/Sora-Variable.ttf')
    };
    this.getUIContext().getFont().registerFont(sora);

    this.tokens.push(EventBus.on(AppEvent.DidUnauthorize, () => {
      this.append('[event] DidUnauthorize — session dropped');
    }));
    this.tokens.push(EventBus.on(AppEvent.CurrentUserDidUpdate, (p: EventPayload) => {
      this.append(`[event] CurrentUserDidUpdate — ${p.user?.displayName ?? '?'}`);
    }));

    const runs: number = this.store.getNumber(BENCH_RUNS, 0) + 1;
    this.store.put(BENCH_RUNS, runs);
    this.append(`ready — launch #${runs}`);
  }

  aboutToDisappear(): void {
    EventBus.off(AppEvent.DidUnauthorize, this.tokens[0]);
    EventBus.off(AppEvent.CurrentUserDidUpdate, this.tokens[1]);
  }

  build() {
    Column({ space: 12 }) {
      Text($r('app.string.app_name'))
        .fontFamily('Sora')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1A1A1A')
      Text('core layer test bench')
        .fontSize(13)
        .fontColor('#8A8A8A')

      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
        this.bench('Secure store', (): void => this.runSecure())
        this.bench('Preferences', (): void => this.runPrefs())
        this.bench('Strings', (): void => this.runStrings())
        this.bench('Dates', (): void => this.runDates())
        this.bench('Errors', (): void => this.runErrors())
        this.bench('Models', (): void => this.runModels())
        this.bench('EventBus', (): void => this.runEvents())
        this.bench('Feed repo', (): void => this.runHttp())
        this.bench('Music repo', (): void => this.runMusic())
        this.bench('DI + mapping', (): void => {
          this.runFake();
        })
        this.bench('ViewModels', (): void => {
          this.runViewModels();
        })
      }
      .width('100%')

      Scroll() {
        Text(this.log.length === 0 ? 'Tap a button.' : this.log)
          .width('100%')
          .fontSize(12)
          .fontFamily('monospace')
          .fontColor('#1A1A1A')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart)
      .backgroundColor('#F4F1EA')
      .borderRadius(12)
      .padding(12)

      Button('Clear')
        .fontSize(13)
        .backgroundColor('#1A1A1A')
        .onClick(() => {
          this.log = '';
        })
    }
    .width('100%')
    .height('100%')
    .padding(20)
    .backgroundColor('#FFFDF8')
  }

  @Builder
  bench(label: string, action: () => void) {
    Button(label)
      .fontSize(12)
      .margin(4)
      .backgroundColor('#2E2A26')
      .onClick(action)
  }

  private append(line: string): void {
    this.log = `${this.log}${line}\n`;
    Logger.info(line);
  }

  // MARK: - Asset Store Kit

  private runSecure(): void {
    this.append('— SecureStore (Asset Store Kit)');
    this.append(`before: ${this.secure.readString(SecureKeys.AUTH_TOKEN) ?? 'null'}`);
    this.append(`save: ${this.secure.saveString(SecureKeys.AUTH_TOKEN, 'demo-token-123')}`);
    this.append(`read: ${this.secure.readString(SecureKeys.AUTH_TOKEN) ?? 'null'}`);
    this.append(`remove: ${this.secure.remove(SecureKeys.AUTH_TOKEN)}`);
    this.append(`after: ${this.secure.readString(SecureKeys.AUTH_TOKEN) ?? 'null'}`);
  }

  // MARK: - ArkData preferences

  private runPrefs(): void {
    this.append('— KeyValueStore (preferences)');
    this.store.put(StoreKeys.HAS_LAUNCHED_BEFORE, true);
    this.store.putStringArray(StoreKeys.blockedUsers('u1'), ['u7', 'u9']);
    this.append(`hasLaunchedBefore: ${this.store.getBool(StoreKeys.HAS_LAUNCHED_BEFORE, false)}`);
    this.append(`blocked(u1): ${JSON.stringify(this.store.getStringArray(StoreKeys.blockedUsers('u1')))}`);
    this.append(`runs: ${this.store.getNumber(BENCH_RUNS, 0)}`);
  }

  // MARK: - Resources (base vs tr_TR)

  private runStrings(): void {
    this.append('— Strings (switch the device language to see tr_TR)');
    this.append(`app_name: ${Strings.get($r('app.string.app_name'))}`);
    this.append(`tab_map: ${Strings.get($r('app.string.tab_map'))}`);
    this.append(`pending(3): ${Strings.format($r('app.string.msg_pending_requests'), 3)}`);
    this.append(`block("anil"): ${Strings.format($r('app.string.block_confirm'), 'anil')}`);
  }

  private runDates(): void {
    this.append('— DateUtil');
    const now: number = Date.now();
    this.append(`30s ago: ${DateUtil.timeAgo(now - 30_000)}`);
    this.append(`5m ago: ${DateUtil.timeAgo(now - 5 * 60_000)}`);
    this.append(`3h ago: ${DateUtil.timeAgo(now - 3 * 3600_000)}`);
    this.append(`2d ago: ${DateUtil.timeAgo(now - 2 * 86_400_000)}`);
    this.append(`parseIso frac: ${DateUtil.toIso(DateUtil.parseIso('2026-12-03T09:15:00.123456Z'))}`);
    this.append(`parseIso junk: ${DateUtil.parseIso('not-a-date', 0)}`);
  }

  // MARK: - ApiError.classify

  private runErrors(): void {
    this.append('— ApiError.classify');
    this.append(`413: ${ApiError.classify(413, undefined, undefined, []).description}`);
    this.append(`409 username: ${ApiError.classify(409, undefined, undefined, ['username']).description}`);
    this.append(`422 avatar: ${ApiError.classify(422, undefined, 'Avatar is too large', []).description}`);
    this.append(`422 boilerplate: ${ApiError.classify(422, undefined, 'Validation failed', []).description}`);
    this.append(`429: ${ApiError.classify(429, undefined, undefined, []).description}`);
    this.append(`503: ${ApiError.classify(503, undefined, undefined, []).description}`);
    this.append(`timeout: ${ApiError.fromTransport(2300028, 'timed out').description}`);
  }

  // MARK: - DTO → model mapping

  private runModels(): void {
    this.append('— Models');
    const userDto: UserDto = {
      id: 'u1',
      display_name: 'Anil',
      username: 'anil',
      friend_count: 12,
      drop_count: 4,
      friend_status: 'friends',
      music_tastes: [
        { type: 'artist', spotify_id: 'a1', name: 'Massive Attack' },
        { type: 'track', spotify_id: 't1', name: 'Teardrop', artist: 'Massive Attack' }
      ]
    };
    const dropDto: DropDto = {
      id: 'd1',
      user: userDto,
      track_name: 'Teardrop',
      artist_name: 'Massive Attack',
      likes_count: 7,
      comments_count: 2,
      liked_by_me: false,
      created_at: '2026-12-03T09:15:00.123Z'
    };

    const user: User = User.fromDto(userDto);
    this.append(`user: ${user.displayName} @${user.username} friend=${user.isFriend}`);
    this.append(`artists=${user.favoriteArtists.length} tracks=${user.favoriteTracks.length}`);

    const drop: Drop = Drop.fromDto(dropDto);
    this.append(`drop: ${drop.trackName} / ${drop.artistName} ${drop.likeCount}likes ${DateUtil.timeAgo(drop.createdAt)}`);
    this.append(`song: ${drop.song.title} id=${drop.song.id} type=${drop.song.type}`);

    // @Trace fields — what the like button mutates in place.
    drop.isLiked = true;
    drop.likeCount += 1;
    this.append(`after like: ${drop.likeCount} liked=${drop.isLiked}`);

    this.append(`sanitized("Anil Aygun_01!") -> "${UsernameRule.sanitized('Anil Aygun_01!')}"`);
    this.append(`isValid("ab")=${UsernameRule.isValid('ab')} isValid("anil.aygun")=${UsernameRule.isValid('anil.aygun')}`);
  }

  private runEvents(): void {
    this.append('— EventBus');
    const user: User = User.fromDto({ id: 'u1', display_name: 'Anil', username: 'anil' });
    EventBus.emit(AppEvent.CurrentUserDidUpdate, { user: user });
  }

  // MARK: - Network Kit

  private runHttp(): void {
    this.append('— DropRepository.feed(1), no token so expect 401');
    this.di.drops.feed(1)
      .then((page: FeedPage) => {
        this.append(`ok: ${page.drops.length} drops hasMore=${page.hasMore}`);
      })
      .catch((error: Object) => {
        this.append(`failed: ${ApiError.describe(error)}`);
      });
  }

  private runMusic(): void {
    this.append('— MusicRepository.searchMusic("teardrop")');
    this.di.music.searchMusic('teardrop')
      .then((songs: Song[]) => {
        const first: string = songs.length > 0 ? songs[0].title : '-';
        this.append(`${songs.length} songs, first=${first}`);
      })
      .catch((error: Object) => {
        this.append(`failed: ${ApiError.describe(error)}`);
      });
  }

  // MARK: - The DI seam, exercised without a server

  /**
   * Builds a second Container with a canned IHttpClient. This is the check that
   * the injection points actually work, and it pins the two mapping rules that
   * are easy to break: profile counts override the ones inside `user`, and
   * embedded drops get the parent user injected.
   */
  private async runFake(): Promise<void> {
    this.append('— Container({ http: fake }) — no network');
    try {
      const profileJson: string = '{"data":{"user":{"id":"u1","display_name":"Anil",'
        + '"username":"anil","friend_count":1,"drop_count":1},"drop_count":9,"friend_count":42,'
        + '"friend_status":"friends","is_blocked_by_me":true,'
        + '"drops":[{"id":"d1","track_name":"Teardrop","artist_name":"Massive Attack","likes_count":3}]}}';
      const profileFake: FakeHttpClient = new FakeHttpClient(profileJson);
      const profile: UserProfile = await new Container({ http: profileFake }).users.profile('u1');

      this.append(`path: ${profileFake.lastPath}`);
      this.append(`counts from envelope: drops=${profile.user.dropCount} friends=${profile.user.friendCount}`);
      this.append(`status=${profile.user.friendStatus} blocked=${profile.isBlocked}`);
      this.append(`embedded drop's user injected: @${profile.drops[0].user.username} / ${profile.drops[0].trackName}`);

      const userFake: FakeHttpClient = new FakeHttpClient('{"data":{"id":"u1","display_name":"Renamed","username":"anil"}}');
      const updated: User | null = await new Container({ http: userFake }).users.updateProfile(
        'Renamed', undefined, '', undefined, [new Artist('a1', 'Portishead', 'https://img/p.jpg')], []);
      this.append(`multipart fields: ${userFake.lastParts.map((part: FormPart) => part.name).join(', ')}`);
      const tastes: FormPart | undefined = userFake.lastParts.find((part: FormPart) => part.name === 'music_tastes');
      this.append(`music_tastes: ${tastes?.value ?? '-'}`);
      this.append(`decoded: ${updated === null ? 'null, caller keeps local state' : updated.displayName}`);
    } catch (err) {
      this.append(`fake run failed: ${err}`);
    }
  }

  // MARK: - ViewModel logic, exercised without a server

  /**
   * Pins the three pieces of ViewModel logic with no obvious place to fail
   * loudly: deep-link parsing, the optimistic like rollback, and how the inbox
   * splits conversations from message requests.
   */
  private async runViewModels(): Promise<void> {
    this.append('— ViewModels on a fake transport');
    try {
      const silent: IHaptics = new SilentHaptics();
      // Real prefs would keep the declined conversation forever, and the
      // fresh-install branch in AppState would touch the real token store.
      const memory: IKeyValueStore = new MemoryStore();

      // 1. Deep links, both schemes plus a URL that is not one.
      const state: AppState = new Container({
        http: new FakeHttpClient(), haptics: silent, prefs: memory
      }).appState;
      state.handleDeepLink('bopspot://drop/abc123');
      this.append(`bopspot://drop/abc123 -> ${state.pendingDropId}`);
      state.handleDeepLink('https://bopspot.app/drop/xyz789?ref=share');
      this.append(`https link with query -> ${state.pendingDropId}`);
      state.handleDeepLink('https://bopspot.app/about');
      this.append(`non-drop link leaves it at ${state.pendingDropId}`);

      // 2. Optimistic like, then a server failure: the count must come back.
      const feedJson: string = '{"data":[{"id":"d1","user":{"id":"u2","username":"ada"},'
        + '"track_name":"Teardrop","likes_count":4,"liked_by_me":false}],"meta":{"has_more":false}}';
      const feedFake: FakeHttpClient = new FakeHttpClient().on('/api/feed', feedJson);
      const feed: FeedViewModel = new Container({
        http: feedFake, haptics: silent, prefs: memory
      }).newFeedViewModel();
      await feed.loadFeed();
      const drop: Drop = feed.drops[0];
      this.append(`loaded: ${drop.trackName} ${drop.likeCount} likes, liked=${drop.isLiked}`);
      feedFake.shouldFail = true;
      await feed.toggleLike(drop);
      this.append(`after a failed like: ${drop.likeCount} likes, liked=${drop.isLiked}`);
      feed.dispose();

      // 3. Inbox split: a friend goes to the list, a stranger to the requests.
      const convJson: string = '{"data":['
        + '{"id":"c1","other_user":{"id":"u2","username":"ada","is_friend":true}},'
        + '{"id":"c2","other_user":{"id":"u3","username":"grace","is_friend":false}}]}';
      const inbox: MessagesViewModel = new Container({
        http: new FakeHttpClient().on('/api/conversations', convJson),
        haptics: silent,
        prefs: memory
      }).newMessagesViewModel();
      await inbox.loadConversations();
      this.append(`inbox=${MyBench.ids(inbox.mainConversations)} requests=${MyBench.ids(inbox.messageRequests)}`);
      inbox.declineRequest(inbox.messageRequests[0]);
      this.append(`after declining: requests=${MyBench.ids(inbox.messageRequests)}`);
      inbox.dispose();
    } catch (err) {
      this.append(`viewmodel run failed: ${err}`);
    }
  }
}

/** Canned transport: records what a repository sent, answers with fixed JSON. */
class FakeHttpClient implements IHttpClient {
  lastPath: string = '';
  lastParts: FormPart[] = [];
  /** When true every send rejects, so rollback paths can be exercised. */
  shouldFail: boolean = false;
  private body: string;
  private byPath: Map<string, string> = new Map<string, string>();

  constructor(body: string = '{"data":[]}') {
    this.body = body;
  }

  /** Answers `body` for any path containing `fragment`. */
  on(fragment: string, body: string): FakeHttpClient {
    this.byPath.set(fragment, body);
    return this;
  }

  async send(path: string, method: http.RequestMethod, jsonBody?: Object): Promise<string> {
    this.lastPath = path;
    if (this.shouldFail) {
      throw new ApiError(ApiErrorKind.ServerDown);
    }
    for (const entry of this.byPath.entries()) {
      if (path.includes(entry[0])) {
        return entry[1];
      }
    }
    return this.body;
  }

  async upload(path: string, method: http.RequestMethod, parts: FormPart[]): Promise<string> {
    this.lastPath = path;
    this.lastParts = parts;
    return this.body;
  }

  async sendWithBearer(path: string, method: http.RequestMethod, bearer: string,
                       jsonBody?: Object): Promise<void> {
    this.lastPath = path;
  }
}

/** In-memory prefs, so a bench run leaves nothing behind in the real store. */
class MemoryStore implements IKeyValueStore {
  private values: Map<string, string | boolean | number> = new Map<string, string | boolean | number>();

  getString(key: string, fallback: string): string {
    const hit: string | boolean | number | undefined = this.values.get(key);
    return typeof hit === 'string' ? hit as string : fallback;
  }

  getBool(key: string, fallback: boolean): boolean {
    const hit: string | boolean | number | undefined = this.values.get(key);
    return typeof hit === 'boolean' ? hit as boolean : fallback;
  }

  getNumber(key: string, fallback: number): number {
    const hit: string | boolean | number | undefined = this.values.get(key);
    return typeof hit === 'number' ? hit as number : fallback;
  }

  getStringArray(key: string): string[] {
    const raw: string = this.getString(key, '');
    return raw.length === 0 ? [] : JSON.parse(raw) as string[];
  }

  put(key: string, value: string | boolean | number): void {
    this.values.set(key, value);
  }

  async putAndFlush(key: string, value: string | boolean | number): Promise<void> {
    this.values.set(key, value);
  }

  async putAll(entries: StoreEntry[]): Promise<void> {
    for (const entry of entries) {
      this.values.set(entry.key, entry.value);
    }
  }

  putStringArray(key: string, value: string[]): void {
    this.put(key, JSON.stringify(value));
  }

  has(key: string): boolean {
    return this.values.has(key);
  }

  remove(key: string): void {
    this.values.delete(key);
  }
}

/** Keeps the bench from buzzing the device on every tap. */
class SilentHaptics implements IHaptics {
  light(): void {
  }

  success(): void {
  }
}

class MyBench {
  static ids(conversations: Conversation[]): string {
    return conversations.length === 0
      ? '-'
      : conversations.map((c: Conversation) => c.id).join('+');
  }
}
