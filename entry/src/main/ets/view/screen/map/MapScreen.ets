import { image } from '@kit.ImageKit';
import { map, mapCommon, MapComponent } from '@kit.MapKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Di } from '../../../di/Container';
import { GeoPoint } from '../../../core/platform/LocationService';
import { Logger } from '../../../core/util/Logger';
import { Drop, MapUser } from '../../../model/Drop';
import { Conversation } from '../../../model/Message';
import { AppState } from '../../../viewmodel/AppState';
import { MapViewModel } from '../../../viewmodel/MapViewModel';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';
import { ChatScreen } from '../messages/ChatScreen';
import { ProfileRoute, ProfileScreen } from '../profile/ProfileScreen';
import { CheckInConsentSheet } from './CheckInConsentSheet';
import { DropSongSheet } from './DropSongSheet';
import { MapDropSheet } from './MapDropSheet';
import { MapUserSheet } from './MapUserSheet';

const DEFAULT_ZOOM: number = 15;
const CHAT_ROUTE: string = 'chat';
const PROFILE_ROUTE: string = 'profile';
/** Gives a pin's network image time to load before the snapshot is taken. */
const PIN_SNAPSHOT_DELAY_MS: number = 500;
/** How long to wait for the map before saying it is not coming. */
const MAP_READY_TIMEOUT_MS: number = 2500;

/** What a pin needs to draw itself, so the snapshot builder stays dumb. */
interface PinSpec {
  key: string;
  latitude: number;
  longitude: number;
  imageUrl: string | undefined;
  badgeUrl: string | undefined;
  ring: ResourceColor;
  badgeCorner: number;
}

/**
 * The map.
 *
 * SwiftUI could place arbitrary views on the map as annotations; Map Kit takes
 * a marker with an image icon, so each pin is rendered from an ArkUI builder
 * into a PixelMap with componentSnapshot and cached. The pulse ring the iOS
 * pins had cannot survive a still image and is dropped.
 */
@ComponentV2
export struct MapScreen {
  @Require @Param appState: AppState;
  @Event onInChatChange: (inChat: boolean) => void = () => {
  };

  @Local vm: MapViewModel = Di.get().newMapViewModel();
  @Local conversation: Conversation | null = null;
  @Local profileUserId: string | null = null;
  @Local showConsent: boolean = false;
  @Local showUserSheet: boolean = false;
  @Local showDropSheet: boolean = false;
  @Local showDropSongSheet: boolean = false;
  /** The map canvas is the one thing here that needs Map Kit and a device. */
  @Local mapReady: boolean = false;
  @Local mapLate: boolean = false;

  private stack: NavPathStack = new NavPathStack();
  private controller: map.MapComponentController | null = null;
  private markers: Map<string, map.Marker> = new Map<string, map.Marker>();
  private iconCache: Map<string, image.PixelMap> = new Map<string, image.PixelMap>();
  /** Bumped on every sync so a late icon cannot add a marker that is gone. */
  private syncGeneration: number = 0;
  private mapOptions: mapCommon.MapOptions = MapScreen.initialOptions();

  private static initialOptions(): mapCommon.MapOptions {
    const point: GeoPoint | null = Di.get().locationService.current();
    const options: mapCommon.MapOptions = {
      position: {
        target: {
          latitude: point?.latitude ?? 0,
          longitude: point?.longitude ?? 0
        },
        zoom: point === null ? 2 : DEFAULT_ZOOM
      }
    };
    return options;
  }

  aboutToAppear(): void {
    this.vm.onAppear();
    // Only complain once the map has had its chance, so a device that is
    // simply slow never flashes the notice.
    setTimeout(() => {
      this.mapLate = true;
    }, MAP_READY_TIMEOUT_MS);
  }

  aboutToDisappear(): void {
    this.vm.onDisappear();
  }

  // MARK: - Sheet mirrors (bindSheet needs a local flag)

  @Monitor('vm.showCheckInConsent')
  onConsentFlag(): void {
    if (this.showConsent !== this.vm.showCheckInConsent) {
      this.showConsent = this.vm.showCheckInConsent;
    }
  }

  @Monitor('showConsent')
  onConsentClosed(): void {
    if (!this.showConsent && this.vm.showCheckInConsent) {
      this.vm.showCheckInConsent = false;
    }
  }

  @Monitor('vm.showUserSheet')
  onUserFlag(): void {
    if (this.showUserSheet !== this.vm.showUserSheet) {
      this.showUserSheet = this.vm.showUserSheet;
    }
  }

  @Monitor('showUserSheet')
  onUserClosed(): void {
    if (!this.showUserSheet && this.vm.showUserSheet) {
      this.vm.showUserSheet = false;
    }
  }

  @Monitor('vm.showDropSheet')
  onDropFlag(): void {
    if (this.showDropSheet !== this.vm.showDropSheet) {
      this.showDropSheet = this.vm.showDropSheet;
    }
  }

  @Monitor('showDropSheet')
  onDropClosed(): void {
    if (!this.showDropSheet && this.vm.showDropSheet) {
      this.vm.showDropSheet = false;
    }
  }

  @Monitor('vm.showDropSongSheet')
  onDropSongFlag(): void {
    if (this.showDropSongSheet !== this.vm.showDropSongSheet) {
      this.showDropSongSheet = this.vm.showDropSongSheet;
    }
  }

  @Monitor('showDropSongSheet')
  onDropSongClosed(): void {
    if (!this.showDropSongSheet && this.vm.showDropSongSheet) {
      this.vm.showDropSongSheet = false;
    }
  }

  @Monitor('vm.showCheckInError')
  onCheckInError(): void {
    if (!this.vm.showCheckInError) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: $r('app.string.map_checkin_failed'),
      message: this.vm.checkInError ?? '',
      confirm: {
        value: $r('app.string.common_ok'),
        action: () => {
          this.vm.dismissCheckInError();
        }
      }
    });
  }

  /** A freshly created drop also belongs to the signed-in user's own list. */
  @Monitor('vm.lastCreatedDrop')
  onDropCreated(): void {
    const drop: Drop | null = this.vm.lastCreatedDrop;
    if (drop !== null) {
      this.appState.addMyDrop(drop);
    }
  }

  @Monitor('vm.nearbyUsers')
  onUsersChanged(): void {
    this.syncMarkers();
  }

  @Monitor('vm.drops')
  onDropsChanged(): void {
    this.syncMarkers();
  }

  // MARK: - Navigation

  @Monitor('conversation')
  onConversationChange(): void {
    const open: boolean = this.conversation !== null;
    if (open) {
      this.stack.pushPathByName(CHAT_ROUTE, null);
    }
    this.onInChatChange(open);
  }

  @Monitor('profileUserId')
  onProfileChange(): void {
    if (this.profileUserId !== null) {
      this.stack.pushPathByName(PROFILE_ROUTE, null);
    }
  }

  // MARK: - Markers

  private specs(): PinSpec[] {
    const specs: PinSpec[] = [];
    for (const mapUser of this.vm.nearbyUsers) {
      specs.push({
        key: `u_${mapUser.id}`,
        latitude: mapUser.latitude,
        longitude: mapUser.longitude,
        imageUrl: mapUser.user.profileImageURL,
        badgeUrl: mapUser.currentDrop?.song.albumArtURL,
        ring: BSColor.live,
        badgeCorner: 4
      });
    }
    for (const drop of this.vm.drops) {
      specs.push({
        key: `d_${drop.id}`,
        latitude: drop.latitude,
        longitude: drop.longitude,
        imageUrl: drop.song.albumArtURL,
        badgeUrl: drop.user.profileImageURL,
        ring: BSColor.accent,
        badgeCorner: 9
      });
    }
    return specs;
  }

  private async syncMarkers(): Promise<void> {
    const controller: map.MapComponentController | null = this.controller;
    if (controller === null) {
      return;
    }
    this.syncGeneration++;
    const generation: number = this.syncGeneration;

    const wanted: Map<string, PinSpec> = new Map<string, PinSpec>();
    for (const spec of this.specs()) {
      wanted.set(spec.key, spec);
    }

    // Drop what is no longer nearby.
    const existing: string[] = Array.from(this.markers.keys());
    for (const key of existing) {
      if (!wanted.has(key)) {
        this.markers.get(key)?.remove();
        this.markers.delete(key);
      }
    }

    for (const entry of wanted.entries()) {
      const key: string = entry[0];
      if (this.markers.has(key)) {
        continue;
      }
      const icon: image.PixelMap | undefined = await this.pinIcon(entry[1]);
      // The list may have moved on while the icon rendered.
      if (generation !== this.syncGeneration || this.markers.has(key)) {
        continue;
      }
      await this.addMarker(controller, entry[1], icon);
    }
  }

  /** Round control floating over the map: recentre, zoom in, zoom out. */
  @Builder
  mapControl(symbol: Resource, place: Edges, action: () => void) {
    Stack() {
      SymbolGlyph(symbol)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor([BSColor.accent])
    }
    .width(44)
    .height(44)
    .backgroundColor(BSColor.surfaceElevated)
    .backgroundBlurStyle(BlurStyle.Thin)
    .borderRadius(22)
    .position(place)
    .onClick(action)
  }

  private zoom(inward: boolean): void {
    const controller: map.MapComponentController | null = this.controller;
    if (controller === null) {
      return;
    }
    controller.animateCamera(inward ? map.zoomIn() : map.zoomOut(), 200);
  }

  private async addMarker(controller: map.MapComponentController, spec: PinSpec,
                          icon: image.PixelMap | undefined): Promise<void> {
    const options: mapCommon.MarkerOptions = {
      position: { latitude: spec.latitude, longitude: spec.longitude },
      clickable: true,
      // Anchor at the centre: these pins are badges, not needles.
      anchorU: 0.5,
      anchorV: 0.5
    };
    if (icon !== undefined) {
      options.icon = icon;
    }
    try {
      const marker: map.Marker = await controller.addMarker(options);
      marker.setTag(spec.key);
      this.markers.set(spec.key, marker);
    } catch (err) {
      Logger.warn(`could not add marker ${spec.key}: ${err}`);
    }
  }

  /** Renders the pin once per image and keeps it; pins repeat as users move. */
  private async pinIcon(spec: PinSpec): Promise<image.PixelMap | undefined> {
    const cacheKey: string = `${spec.imageUrl ?? '-'}|${spec.badgeUrl ?? '-'}|${spec.badgeCorner}`;
    const cached: image.PixelMap | undefined = this.iconCache.get(cacheKey);
    if (cached !== undefined) {
      return cached;
    }
    try {
      const snapshot: image.PixelMap = await this.getUIContext()
        .getComponentSnapshot()
        .createFromBuilder(() => {
          this.pin(spec);
        }, PIN_SNAPSHOT_DELAY_MS, false);
      this.iconCache.set(cacheKey, snapshot);
      return snapshot;
    } catch (err) {
      // Map Kit draws its default marker when no icon is given.
      Logger.warn(`pin snapshot failed: ${err}`);
      return undefined;
    }
  }

  @Builder
  pin(spec: PinSpec) {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Stack() {
        if (spec.imageUrl !== undefined) {
          Image(spec.imageUrl)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Cover)
            .draggable(false)
        }
      }
      .width(46)
      .height(46)
      .backgroundColor(BSColor.surfaceHigh)
      .borderRadius(23)
      .borderWidth(2)
      .borderColor(spec.ring)
      .clip(true)

      if (spec.badgeUrl !== undefined) {
        Image(spec.badgeUrl)
          .width(18)
          .height(18)
          .objectFit(ImageFit.Cover)
          .borderRadius(spec.badgeCorner)
          .borderWidth(1.5)
          .borderColor(spec.ring)
          .draggable(false)
          .offset({ x: 3, y: 3 })
      }
    }
    .width(56)
    .height(56)
  }

  // MARK: - Sheets

  @Builder
  consentSheet() {
    CheckInConsentSheet({
      onConfirm: () => {
        this.vm.showCheckInConsent = false;
        this.vm.confirmCheckIn();
      },
      onCancel: () => {
        this.vm.showCheckInConsent = false;
      }
    })
  }

  @Builder
  userSheet() {
    if (this.vm.selectedUser !== null) {
      MapUserSheet({
        mapUser: this.vm.selectedUser,
        onClose: () => {
          this.vm.showUserSheet = false;
        },
        onOpenChat: (conversation: Conversation) => {
          this.vm.showUserSheet = false;
          this.conversation = conversation;
        },
        onOpenProfile: (userId: string) => {
          this.vm.showUserSheet = false;
          this.profileUserId = userId;
        },
        onBlock: () => {
          this.vm.blockUser(this.vm.selectedUser!.user.id);
        }
      })
    }
  }

  @Builder
  dropSheet() {
    if (this.vm.selectedDrop !== null) {
      MapDropSheet({
        drop: this.vm.selectedDrop,
        isOwnDrop: this.vm.selectedDrop!.user.id === this.appState.currentUser?.id,
        // friendUserIds is the authoritative "friends" set: a map drop may not
        // carry friendStatus, but the user field still knows about a pending
        // request, which the set does not track.
        friendStatus: this.vm.friendUserIds.has(this.vm.selectedDrop!.user.id)
          ? 'friends'
          : this.vm.selectedDrop!.user.friendStatus,
        onClose: () => {
          this.vm.showDropSheet = false;
        },
        onOpenChat: (conversation: Conversation) => {
          this.vm.showDropSheet = false;
          this.conversation = conversation;
        },
        onOpenProfile: (userId: string) => {
          this.vm.showDropSheet = false;
          this.profileUserId = userId;
        }
      })
    }
  }

  @Builder
  dropSongSheet() {
    DropSongSheet({
      vm: this.vm,
      onClose: () => {
        this.vm.showDropSongSheet = false;
      }
    })
  }

  @Builder
  destination(name: string) {
    NavDestination() {
      if (name === CHAT_ROUTE && this.conversation !== null) {
        ChatScreen({
          conversation: this.conversation,
          appState: this.appState,
          onBack: () => {
            this.stack.pop();
            this.conversation = null;
          }
        })
      } else if (name === PROFILE_ROUTE && this.profileUserId !== null) {
        ProfileScreen({
          userId: this.profileUserId,
          appState: this.appState,
          onOpenChat: (conversation: Conversation) => {
            this.conversation = conversation;
          },
          onOpenRoute: (route: ProfileRoute) => {
            // Someone else's profile only offers block / unblock.
          }
        })
      }
    }
    .hideTitleBar(true)
    .backgroundColor(BSColor.bgPrimary)
    .onBackPressed((): boolean => {
      this.conversation = null;
      this.profileUserId = null;
      return false;
    })
  }

  build() {
    Navigation(this.stack) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        // Sits behind the canvas: without it a map that does not render leaves
        // the controls floating on nothing, which reads as a broken screen.
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor(BSColor.bgSecondary)

        if (!this.mapReady && this.mapLate) {
          Column({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.map'))
              .fontSize(40)
              .fontColor([BSColor.textTertiary])
            Text($r('app.string.map_unavailable'))
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.textSecondary)
            Text($r('app.string.map_unavailable_body'))
              .fontSize(BSText.caption.size)
              .fontWeight(BSText.caption.weight)
              .fontColor(BSColor.textTertiary)
              .textAlign(TextAlign.Center)
              .padding({ left: 48, right: 48 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
        }

        MapComponent({
          mapOptions: this.mapOptions,
          mapCallback: (err: BusinessError, controller: map.MapComponentController) => {
            if (err) {
              Logger.error(`map failed to initialise: ${err.message}`);
              return;
            }
            this.controller = controller;
            this.mapReady = true;
            controller.setMyLocationEnabled(true);
            controller.setMyLocationControlsEnabled(false);
            // Map Kit pins its own zoom buttons to the right edge and exposes no
            // position for them (unlike the scale and compass), so ours replace them.
            controller.setZoomControlsEnabled(false);
            controller.on('markerClick', (marker: map.Marker) => {
              this.onMarkerTap(marker);
            });
            this.syncMarkers();
          }
        })
          .width('100%')
          .height('100%')

        this.mapControl($r('sys.symbol.navigation'), { top: 50, right: 10 }, () => {
          this.recentre();
        })

        this.mapControl($r('sys.symbol.plus_magnifyingglass'), { bottom: 122, left: 10 }, () => {
          this.zoom(true);
        })

        this.mapControl($r('sys.symbol.minus_magnifyingglass'), { bottom: 70, left: 10 }, () => {
          this.zoom(false);
        })

        // Check in, then drop.
        Column({ space: 12 }) {
          Row({ space: 6 }) {
            if (this.vm.isCheckingIn) {
              LoadingProgress()
                .width(16)
                .height(16)
                .color(this.vm.isCheckedIn ? BSColor.textInverse : BSColor.textPrimary)
            } else {
              SymbolGlyph($r('sys.symbol.dot_radiowaves_left_and_right'))
                .fontSize(13)
                .fontColor([this.vm.isCheckedIn ? Color.White : BSColor.textPrimary])
            }
            Text(this.vm.isCheckedIn
              ? $r('app.string.map_checked_in')
              : $r('app.string.map_check_in'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.vm.isCheckedIn ? Color.White : BSColor.textPrimary)
          }
          .padding({ left: 14, right: 14, top: 9, bottom: 9 })
          .backgroundColor(this.vm.isCheckedIn ? BSColor.live : BSColor.surfaceElevated)
          .backgroundBlurStyle(this.vm.isCheckedIn ? BlurStyle.NONE : BlurStyle.Thin)
          .borderRadius(BSRadius.PILL)
          .onClick(() => {
            if (this.vm.isCheckingIn) {
              return;
            }
            if (this.vm.isCheckedIn) {
              this.vm.checkOut();
            } else {
              this.vm.requestCheckIn();
            }
          })

          Stack() {
            SymbolGlyph($r('sys.symbol.plus'))
              .fontSize(26)
              .fontWeight(FontWeight.Medium)
              .fontColor([BSColor.textInverse])
          }
          .width(64)
          .height(64)
          .backgroundColor(BSColor.accent)
          .borderRadius(32)
          .shadow({ radius: 24, color: BSColor.overlay, offsetY: 8 })
          .onClick(() => {
            // No reset here any more: a drop left half-composed is restored on
            // launch, and wiping it on open would throw that away. The flow is
            // cleared once the drop actually goes out.
            this.vm.showDropSongSheet = true;
          })
        }
        .alignItems(HorizontalAlign.End)
        .margin({ right: 20, bottom: 20 })
      }
      .width('100%')
      .height('100%')
      .bindSheet($$this.showConsent, this.consentSheet(), {
        height: 360,
        dragBar: true,
        showClose: false
      })
      .bindSheet($$this.showUserSheet, this.userSheet(), {
        height: SheetSize.MEDIUM,
        dragBar: true,
        showClose: false
      })
      .bindSheet($$this.showDropSheet, this.dropSheet(), {
        height: SheetSize.MEDIUM,
        dragBar: true,
        showClose: false
      })
      .bindSheet($$this.showDropSongSheet, this.dropSongSheet(), {
        height: SheetSize.LARGE,
        dragBar: true,
        showClose: false
      })
    }
    .hideTitleBar(true)
    .mode(NavigationMode.Stack)
    .navDestination(this.destination)
    .backgroundColor(BSColor.bgPrimary)
  }

  private onMarkerTap(marker: map.Marker): void {
    const key: string = marker.getTag() as string;
    if (key.startsWith('u_')) {
      const id: string = key.substring(2);
      const hit: MapUser | undefined = this.vm.nearbyUsers.find((u: MapUser) => u.id === id);
      if (hit !== undefined) {
        this.vm.selectUser(hit);
      }
      return;
    }
    const dropId: string = key.substring(2);
    const drop: Drop | undefined = this.vm.drops.find((d: Drop) => d.id === dropId);
    if (drop !== undefined) {
      this.vm.selectDrop(drop);
    }
  }

  private recentre(): void {
    const point: GeoPoint | null = this.vm.userCoordinate();
    const controller: map.MapComponentController | null = this.controller;
    if (point === null || controller === null) {
      return;
    }
    const target: mapCommon.LatLng = { latitude: point.latitude, longitude: point.longitude };
    controller.animateCamera(map.newLatLng(target, DEFAULT_ZOOM), 400);
  }
}
