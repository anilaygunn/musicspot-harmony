import { Di } from '../../di/Container';
import { StoreKeys } from '../../core/storage/KeyValueStore';
import { NotificationRoute, NotificationRouteKind } from '../../core/platform/NotificationService';
import { Logger } from '../../core/util/Logger';
import { Drop } from '../../model/Drop';
import { User } from '../../model/User';
import { AppState } from '../../viewmodel/AppState';
import { FeedViewModel } from '../../viewmodel/FeedViewModel';
import { AsyncImage } from '../component/AsyncImage';
import { BSColor, BSRadius, BSText } from '../theme/Theme';
import { DropDetailSheet } from './feed/DropDetailSheet';
import { FeedScreen } from './feed/FeedScreen';
import { MapScreen } from './map/MapScreen';
import { MessagesScreen } from './messages/MessagesScreen';
import { PeopleScreen } from './people/PeopleScreen';
import { ProfileTab } from './profile/ProfileTab';

const TAB_MAP: number = 0;
const TAB_FEED: number = 1;
const TAB_MESSAGES: number = 2;
const TAB_PEOPLE: number = 3;
const TAB_PROFILE: number = 4;

const BAR_HEIGHT: number = 64;

/**
 * The signed-in shell: five tabs behind a floating capsule bar.
 *
 * Tabs are created on first selection and kept alive after that, so switching
 * back preserves what the screen was doing. Without that, opening the app
 * would boot five ViewModels and fire five rounds of requests while only the
 * map is visible.
 */
@ComponentV2
export struct MainTabShell {
  @Require @Param appState: AppState;

  @Local selected: number = MainTabShell.restoredTab();
  @Local loaded: Set<number> = new Set<number>([TAB_MAP, this.selected]);
  /** The bar steps aside for a chat, which has its own header. */
  @Local messagesInChat: boolean = false;
  @Local peopleInChat: boolean = false;
  @Local profileInChat: boolean = false;
  @Local mapInChat: boolean = false;
  /** Set when a notification named one conversation; Messages consumes it. */
  @Local openConversationId: string | null = null;

  /** A drop opened from a link gets its own ViewModel, as on iOS. */
  @Local deepLinkVm: FeedViewModel = Di.get().newFeedViewModel();
  @Local showDeepLinkDrop: boolean = false;

  aboutToAppear(): void {
    this.loadBadges();
    Di.get().sockets.connectToInbox();
    this.startNotifications();
    // A tap or a link that landed before this screen existed is already waiting.
    this.consumePendingDrop();
    this.consumePendingRoute();
  }

  /**
   * Permission, then the device token bound to this account. The token can
   * change between launches, so it is re-sent every time — sign-out unbinds
   * it with the bearer it was registered under.
   */
  private async startNotifications(): Promise<void> {
    const notifications = Di.get().notifications;
    notifications.clearBadge();
    await notifications.requestPermission();
    const token: string | null = await notifications.registerToken();
    if (token === null) {
      return;
    }
    try {
      await Di.get().users.registerDeviceToken(token);
    } catch (err) {
      Logger.warn(`device token not registered: ${err}`);
    }
  }

  aboutToDisappear(): void {
    this.deepLinkVm.dispose();
  }

  @Monitor('appState.pendingDropId')
  onPendingDrop(): void {
    this.consumePendingDrop();
  }

  @Monitor('appState.pendingRoute')
  onPendingRoute(): void {
    this.consumePendingRoute();
  }

  /** The port of iOS's handleRoute: pick the tab, then the thing inside it. */
  private consumePendingRoute(): void {
    const route: NotificationRoute | null = this.appState.pendingRoute;
    if (route === null) {
      return;
    }
    this.appState.pendingRoute = null;
    if (route.kind === NotificationRouteKind.Messages) {
      this.select(TAB_MESSAGES);
      this.openConversationId = route.conversationId ?? null;
    } else if (route.kind === NotificationRouteKind.FriendRequests) {
      this.select(TAB_PEOPLE);
    } else if (route.kind === NotificationRouteKind.Drop) {
      this.select(TAB_FEED);
      if (route.dropId !== undefined) {
        this.openDrop(route.dropId);
      }
    } else {
      this.select(TAB_FEED);
    }
  }

  private consumePendingDrop(): void {
    const dropId: string | null = this.appState.pendingDropId;
    if (dropId === null) {
      return;
    }
    this.appState.pendingDropId = null;
    this.openDrop(dropId);
  }

  private async openDrop(dropId: string): Promise<void> {
    try {
      const drop: Drop = await Di.get().drops.getDrop(dropId);
      this.deepLinkVm.openDetail(drop);
      this.showDeepLinkDrop = true;
    } catch (err) {
      Logger.warn(`deep-linked drop ${dropId} could not be opened: ${err}`);
    }
  }

  private async loadBadges(): Promise<void> {
    try {
      this.appState.friendRequestCount = (await Di.get().friends.requests()).length;
    } catch (err) {
      // The badge is not worth an error banner.
    }
  }

  /** Where the user was last. A tab is cheap to lose, so no forced flush. */
  private static restoredTab(): number {
    const tab: number = Di.get().prefs.getNumber(StoreKeys.SELECTED_TAB, TAB_MAP);
    return tab >= TAB_MAP && tab <= TAB_PROFILE ? tab : TAB_MAP;
  }

  private select(tab: number): void {
    this.loaded.add(tab);
    Di.get().prefs.put(StoreKeys.SELECTED_TAB, tab);
    if (tab === this.selected) {
      // ponytail: same-tab tap pops that tab to its root once Messages,
      // People and Profile have navigation stacks of their own.
      return;
    }
    this.selected = tab;
  }

  @Builder
  deepLinkSheet() {
    DropDetailSheet({
      vm: this.deepLinkVm,
      appState: this.appState,
      onClose: () => {
        this.showDeepLinkDrop = false;
      }
    })
  }

  build() {
    // A Column, not a Stack: on iOS the bar was a bottom safeAreaInset, which
    // reserves its height so content lays out above it. Overlaying it left the
    // map's check-in pill and the last row of every list behind the bar.
    Column() {
      Tabs({ index: this.selected }) {
        TabContent() {
          MapScreen({
            appState: this.appState,
            onInChatChange: (inChat: boolean) => {
              this.mapInChat = inChat;
            }
          })
        }
        .tabBar('')

        TabContent() {
          if (this.loaded.has(TAB_FEED)) {
            FeedScreen({ appState: this.appState })
          }
        }
        .tabBar('')

        TabContent() {
          if (this.loaded.has(TAB_MESSAGES)) {
            MessagesScreen({
              appState: this.appState,
              openConversationId: this.openConversationId,
              onInChatChange: (inChat: boolean) => {
                this.messagesInChat = inChat;
              },
              onConversationOpened: () => {
                this.openConversationId = null;
              }
            })
          }
        }
        .tabBar('')

        TabContent() {
          if (this.loaded.has(TAB_PEOPLE)) {
            PeopleScreen({
              appState: this.appState,
              onInChatChange: (inChat: boolean) => {
                this.peopleInChat = inChat;
              }
            })
          }
        }
        .tabBar('')

        TabContent() {
          if (this.loaded.has(TAB_PROFILE)) {
            ProfileTab({
              appState: this.appState,
              onInChatChange: (inChat: boolean) => {
                this.profileInChat = inChat;
              }
            })
          }
        }
        .tabBar('')
      }
      .barHeight(0)
      .scrollable(false)
      .animationDuration(180)
      .width('100%')
      .layoutWeight(1)

      if (!(this.selected === TAB_MESSAGES && this.messagesInChat)
        && !(this.selected === TAB_PEOPLE && this.peopleInChat)
        && !(this.selected === TAB_PROFILE && this.profileInChat)
        && !(this.selected === TAB_MAP && this.mapInChat)) {
        this.tabBar()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
    .bindSheet($$this.showDeepLinkDrop, this.deepLinkSheet(), {
      height: SheetSize.LARGE,
      dragBar: true,
      showClose: false
    })
  }

  @Builder
  tabBar() {
    Row() {
      this.tabItem(TAB_MAP, $r('sys.symbol.map'), $r('sys.symbol.map'), $r('app.string.tab_map'), 0, false)
      this.tabItem(TAB_FEED, $r('sys.symbol.waveform'), $r('sys.symbol.waveform'), $r('app.string.tab_feed'), 0, false)
      this.tabItem(TAB_MESSAGES, $r('sys.symbol.message'), $r('sys.symbol.message_fill'), $r('app.string.tab_messages'), 0, false)
      this.tabItem(TAB_PEOPLE, $r('sys.symbol.person_2'), $r('sys.symbol.person_2_fill'), $r('app.string.tab_people'),
        this.appState.friendRequestCount, false)
      this.tabItem(TAB_PROFILE, $r('sys.symbol.person'), $r('sys.symbol.person_fill'), $r('app.string.tab_profile'), 0, true)
    }
    .height(BAR_HEIGHT)
    .padding({ left: 8, right: 8 })
    .backgroundColor(BSColor.surfaceElevated)
    .backgroundBlurStyle(BlurStyle.Thin)
    .borderRadius(BSRadius.PILL)
    .margin({ left: 20, right: 20, bottom: 8 })
    .shadow({ radius: 24, color: BSColor.overlay, offsetY: 8 })
  }

  @Builder
  tabItem(tab: number, icon: Resource, filled: Resource, label: ResourceStr,
          badge: number, isProfile: boolean) {
    Column({ space: 3 }) {
      // The accent dot is what marks the active tab.
      Circle()
        .width(4)
        .height(4)
        .fill(this.selected === tab ? BSColor.accent : Color.Transparent)

      Stack({ alignContent: Alignment.TopEnd }) {
        if (isProfile) {
          // The profile tab wears the user's own avatar; currentUser updates
          // right after every photo change, so this follows along.
          AsyncImage({ url: this.appState.currentUser?.profileImageURL, side: 24, corner: 12 })
            .borderWidth(this.selected === tab ? 1.5 : 1)
            .borderColor(this.selected === tab ? BSColor.accent : BSColor.hairline)
            .borderRadius(12)
        } else {
          SymbolGlyph(this.selected === tab ? filled : icon)
            .fontSize(20)
            .fontColor([this.selected === tab ? BSColor.accent : BSColor.textTertiary])
        }

        if (badge > 0) {
          Text(badge > 99 ? '99+' : `${badge}`)
            .fontSize(BSText.micro.size)
            .fontWeight(BSText.micro.weight)
            .fontColor(Color.White)
            .padding({ left: 4, right: 4, top: 2, bottom: 2 })
            .backgroundColor(BSColor.danger)
            .borderRadius(BSRadius.PILL)
            .offset({ x: 12, y: -6 })
        }
      }
      .height(24)
      .scale({
        x: this.selected === tab ? 1.08 : 1,
        y: this.selected === tab ? 1.08 : 1
      })
      .animation({ duration: 250, curve: Curve.Friction })

      Text(label)
        .fontSize(9)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.selected === tab ? BSColor.accent : BSColor.textTertiary)
        .letterSpacing(0.4)
        .textCase(TextCase.UpperCase)
    }
    .layoutWeight(1)
    .padding({ top: 6, bottom: 6 })
    .onClick(() => {
      this.select(tab);
    })
  }
}
