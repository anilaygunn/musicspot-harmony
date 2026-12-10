import { AppEvent, EventBus, EventPayload } from '../core/events/EventBus';
import { IKeyValueStore, StoreKeys } from '../core/storage/KeyValueStore';
import { ISecureStore, SecureKeys } from '../core/storage/SecureStore';
import { NotificationRoute } from '../core/platform/NotificationService';
import { Logger } from '../core/util/Logger';
import { Drop } from '../model/Drop';
import { UserDto } from '../model/Dto';
import { User } from '../model/User';
import { UserRepository } from '../repository/UserRepository';

export enum AppRoute {
  Splash,
  Auth,
  Onboarding,
  Main
}

@ObservedV2
export class AppState {
  @Trace currentRoute: AppRoute = AppRoute.Splash;
  @Trace currentUser: User | null = null;
  @Trace myDrops: Drop[] = [];
  @Trace pendingDropId: string | null = null;
  @Trace pendingRoute: NotificationRoute | null = null;
  @Trace blockedUserIds: Set<string> = new Set<string>();
  @Trace blockedUsers: User[] = [];
  @Trace friendRequestCount: number = 0;

  private secure: ISecureStore;
  private prefs: IKeyValueStore;
  private users: UserRepository;

  constructor(secure: ISecureStore, prefs: IKeyValueStore, users: UserRepository) {
    this.secure = secure;
    this.prefs = prefs;
    this.users = users;

    if (!this.prefs.getBool(StoreKeys.HAS_LAUNCHED_BEFORE, false)) {
      this.prefs.put(StoreKeys.HAS_LAUNCHED_BEFORE, true);
      this.secure.remove(SecureKeys.AUTH_TOKEN);
    }

    EventBus.on(AppEvent.DidUnauthorize, () => {
      this.currentUser = null;
      this.currentRoute = AppRoute.Auth;
    });

    EventBus.on(AppEvent.UserDidBlock, (payload: EventPayload) => {
      const userId: string | undefined = payload.userId;
      if (userId === undefined) {
        return;
      }
      this.blockedUserIds.add(userId);
      const blocked: User | undefined = payload.user;
      if (blocked !== undefined && !this.blockedUsers.some((u: User) => u.id === userId)) {
        this.blockedUsers.unshift(blocked);
        this.saveBlockedUsers();
      }
    });

    EventBus.on(AppEvent.UserDidUnblock, (payload: EventPayload) => {
      const userId: string | undefined = payload.userId;
      if (userId === undefined) {
        return;
      }
      this.blockedUserIds.delete(userId);
      this.blockedUsers = this.blockedUsers.filter((u: User) => u.id !== userId);
      this.saveBlockedUsers();
    });
  }

  handleDeepLink(uri: string): void {
    const id: string | null = AppState.dropIdFrom(uri);
    if (id !== null) {
      this.pendingDropId = id;
    }
  }

  private static dropIdFrom(uri: string): string | null {
    const lower: string = uri.toLowerCase();
    let rest: string | null = null;
    if (lower.startsWith('bopspot://drop/')) {
      rest = uri.substring('bopspot://drop/'.length);
    } else if (lower.startsWith('https://bopspot.app/drop/')) {
      rest = uri.substring('https://bopspot.app/drop/'.length);
    }
    if (rest === null) {
      return null;
    }
    const id: string = rest.split('/')[0].split('?')[0];
    return id.length > 0 ? id : null;
  }

  addMyDrop(drop: Drop): void {
    if (this.myDrops.some((d: Drop) => d.id === drop.id)) {
      return;
    }
    this.myDrops.unshift(drop);
  }

  async checkAuthState(): Promise<void> {
    const token: string | null = this.secure.readString(SecureKeys.AUTH_TOKEN);
    if (token === null || token.length === 0) {
      this.currentRoute = AppRoute.Auth;
      return;
    }
    try {
      const user: User = await this.users.myUser();
      this.currentUser = user;
      this.loadBlockedUsers(user.id);
      this.currentRoute = user.username.length === 0 ? AppRoute.Onboarding : AppRoute.Main;
    } catch (err) {
      this.secure.remove(SecureKeys.AUTH_TOKEN);
      this.currentRoute = AppRoute.Auth;
    }
  }

  signIn(token: string, isNewUser: boolean): void {
    this.secure.saveString(SecureKeys.AUTH_TOKEN, token);
    this.currentRoute = isNewUser ? AppRoute.Onboarding : AppRoute.Main;
  }

  signOut(): void {
    const bearer: string | null = this.secure.readString(SecureKeys.AUTH_TOKEN);
    const deviceToken: string = this.prefs.getString(StoreKeys.LAST_DEVICE_TOKEN, '');
    if (bearer !== null && bearer.length > 0 && deviceToken.length > 0) {
      this.users.unregisterDeviceToken(deviceToken, bearer);
    }

    this.secure.remove(SecureKeys.AUTH_TOKEN);
    this.currentUser = null;
    this.myDrops = [];
    this.blockedUsers = [];
    this.blockedUserIds = new Set<string>();
    this.currentRoute = AppRoute.Auth;
  }

  private loadBlockedUsers(userId: string): void {
    const raw: string = this.prefs.getString(StoreKeys.blockedUsers(userId), '');
    if (raw.length > 0) {
      try {
        this.applyBlocked(User.fromDtoList(JSON.parse(raw) as UserDto[]));
      } catch (err) {
        Logger.warn(`blocked-user cache unreadable: ${err}`);
      }
    }
    this.refreshBlockedUsers();
  }

  async refreshBlockedUsers(): Promise<void> {
    try {
      this.applyBlocked(await this.users.blockedUsers());
      this.saveBlockedUsers();
    } catch (err) {
    }
  }

  private applyBlocked(users: User[]): void {
    this.blockedUsers = users;
    const ids: Set<string> = new Set<string>();
    for (const user of users) {
      ids.add(user.id);
    }
    this.blockedUserIds = ids;
  }

  private saveBlockedUsers(): void {
    const userId: string | undefined = this.currentUser?.id;
    if (userId === undefined) {
      return;
    }
    const dtos: UserDto[] = this.blockedUsers.map((user: User) => user.toDto());
    this.prefs.put(StoreKeys.blockedUsers(userId), JSON.stringify(dtos));
  }
}
