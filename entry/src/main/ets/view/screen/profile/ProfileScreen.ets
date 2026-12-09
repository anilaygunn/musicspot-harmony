import { SymbolGlyphModifier } from '@kit.ArkUI';
import { Di } from '../../../di/Container';
import { AppEvent, EventBus } from '../../../core/events/EventBus';
import { Strings } from '../../../core/util/Strings';
import { Drop } from '../../../model/Drop';
import { Conversation } from '../../../model/Message';
import { Artist, Song } from '../../../model/Song';
import { User } from '../../../model/User';
import { AppState } from '../../../viewmodel/AppState';
import { FeedViewModel } from '../../../viewmodel/FeedViewModel';
import { ProfileViewModel } from '../../../viewmodel/ProfileViewModel';
import { AsyncImage } from '../../component/AsyncImage';
import { SummaryChip } from '../../component/MusicChip';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';
import { DropDetailSheet } from '../feed/DropDetailSheet';
import { EditProfileSheet } from './EditProfileSheet';
import { MusicTasteEditor } from './MusicTasteEditor';

const COLUMNS: number = 3;
const AVATAR_SIZE: number = 80;

/** Settings rows the overflow menu offers; the host decides what to show. */
export enum ProfileRoute {
  BlockedUsers = 'blocked',
  Privacy = 'privacy',
  Terms = 'terms',
  Contact = 'contact'
}

/**
 * A profile, own or someone else's.
 *
 * The screen owns no navigation of its own: the profile tab wraps it in a
 * Navigation, and when it is pushed from People it is already inside that
 * stack. Anything that needs a push leaves through an event.
 */
@ComponentV2
export struct ProfileScreen {
  /** null means the signed-in user's own profile. */
  @Param userId: string | null = null;
  @Require @Param appState: AppState;
  @Event onOpenChat: (conversation: Conversation) => void = () => {
  };
  @Event onOpenRoute: (route: ProfileRoute) => void = () => {
  };

  @Local vm: ProfileViewModel = Di.get().newProfileViewModel();
  @Local dropVm: FeedViewModel = Di.get().newFeedViewModel();
  @Local showEdit: boolean = false;
  @Local editingTaste: boolean = false;
  @Local showDropDetail: boolean = false;

  /**
   * True for the own-profile tab, when the caller passed our own id, or when
   * the loaded profile turns out to be us — that last case covers tapping your
   * own drop on the map before currentUser was known.
   */
  private isOwnProfile(): boolean {
    const currentId: string | undefined = this.appState.currentUser?.id;
    if (currentId === undefined) {
      return this.userId === null;
    }
    return this.userId === null || this.userId === currentId || this.vm.user?.id === currentId;
  }

  aboutToAppear(): void {
    if (this.isOwnProfile()) {
      this.refreshOwnProfile();
    } else if (this.userId !== null) {
      this.vm.loadProfile(this.userId, this.appState.currentUser?.id ?? '');
    }
  }

  aboutToDisappear(): void {
    this.vm.dispose();
    this.dropVm.dispose();
  }

  @Monitor('dropVm.showDropDetail')
  onDropSheet(): void {
    if (this.showDropDetail !== this.dropVm.showDropDetail) {
      this.showDropDetail = this.dropVm.showDropDetail;
    }
  }

  @Monitor('showDropDetail')
  onDropSheetClosed(): void {
    if (!this.showDropDetail && this.dropVm.showDropDetail) {
      this.dropVm.showDropDetail = false;
    }
  }

  private async refreshOwnProfile(): Promise<void> {
    await this.vm.loadOwnProfile();
    this.appState.myDrops = this.vm.drops;
    if (this.vm.user !== null) {
      this.appState.currentUser = this.vm.user;
    }
  }

  /**
   * Closing the edit sheet broadcasts what was just saved instead of
   * re-fetching /me: a fetch racing the PATCH can answer with stale data and
   * visibly revert the edit. The map and the feed listen for this.
   */
  private onEditClosed(): void {
    this.showEdit = false;
    const updated: User | null = this.vm.user;
    if (this.vm.profileSaved && updated !== null) {
      this.appState.currentUser = updated;
      EventBus.emit(AppEvent.CurrentUserDidUpdate, { user: updated });
    }
  }

  private async saveMusicTaste(): Promise<void> {
    await this.vm.saveMusicTaste();
    if (this.vm.errorMessage !== null) {
      // The editor stays open so the user can retry.
      return;
    }
    this.editingTaste = false;
    // preserveMusicTastes: saveMusicTaste already applied the right local
    // state; the server's merged response must not overwrite it.
    await this.vm.loadOwnProfile(true);
    this.appState.myDrops = this.vm.drops;
    if (this.vm.user !== null) {
      this.appState.currentUser = this.vm.user;
      EventBus.emit(AppEvent.CurrentUserDidUpdate, { user: this.vm.user });
    }
  }

  private async deleteAccount(): Promise<void> {
    try {
      await Di.get().users.deleteAccount();
    } catch (err) {
      // Sign out regardless: the user asked to be gone.
    }
    this.appState.signOut();
  }

  private async openChat(user: User): Promise<void> {
    try {
      this.onOpenChat(await this.vm.startConversation(user.id));
    } catch (err) {
      // Nothing to show; iOS swallowed this too.
    }
  }

  private async sendMessageRequest(user: User): Promise<void> {
    try {
      await this.vm.startConversation(user.id);
    } catch (err) {
      // Best effort.
    }
    this.getUIContext().showAlertDialog({
      title: $r('app.string.msg_request_sent_title'),
      message: Strings.format($r('app.string.msg_request_sent_body'), user.displayName),
      confirm: {
        value: $r('app.string.common_ok'),
        action: () => {
        }
      }
    });
  }

  private confirmSignOut(): void {
    this.getUIContext().showAlertDialog({
      title: $r('app.string.profile_sign_out'),
      message: Strings.get($r('app.string.profile_sign_out_q')),
      primaryButton: {
        value: $r('app.string.profile_sign_out'),
        fontColor: BSColor.danger,
        action: () => {
          this.appState.signOut();
        }
      },
      secondaryButton: {
        value: $r('app.string.common_cancel'),
        action: () => {
        }
      }
    });
  }

  private confirmDeleteAccount(): void {
    this.getUIContext().showAlertDialog({
      title: $r('app.string.profile_delete_account'),
      message: Strings.get($r('app.string.profile_delete_warning')),
      primaryButton: {
        value: $r('app.string.common_delete'),
        fontColor: BSColor.danger,
        action: () => {
          this.deleteAccount();
        }
      },
      secondaryButton: {
        value: $r('app.string.common_cancel'),
        action: () => {
        }
      }
    });
  }

  private confirmBlock(): void {
    const name: string = this.vm.user?.displayName ?? '';
    const blocked: boolean = this.vm.isBlocked;
    this.getUIContext().showAlertDialog({
      title: blocked ? $r('app.string.common_unblock') : $r('app.string.profile_block_user'),
      message: Strings.format(
        blocked ? $r('app.string.unblock_confirm') : $r('app.string.block_confirm'), name),
      primaryButton: {
        value: blocked ? $r('app.string.common_unblock') : $r('app.string.common_block'),
        fontColor: BSColor.danger,
        action: () => {
          if (blocked) {
            this.vm.unblockUser();
          } else {
            this.vm.blockUser();
          }
        }
      },
      secondaryButton: {
        value: $r('app.string.common_cancel'),
        action: () => {
        }
      }
    });
  }

  private dropRows(): Drop[][] {
    const source: Drop[] = this.isOwnProfile() ? this.appState.myDrops : this.vm.drops;
    const rows: Drop[][] = [];
    for (let i = 0; i < source.length; i += COLUMNS) {
      rows.push(source.slice(i, i + COLUMNS));
    }
    return rows;
  }

  @Builder
  editSheet() {
    EditProfileSheet({
      vm: this.vm,
      onClose: () => {
        this.onEditClosed();
      }
    })
  }

  @Builder
  dropSheet() {
    DropDetailSheet({
      vm: this.dropVm,
      appState: this.appState,
      onClose: () => {
        this.dropVm.showDropDetail = false;
      }
    })
  }

  @Builder
  overflowMenu() {
    Menu() {
      if (this.isOwnProfile()) {
        MenuItem({ symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.person_2')), content: $r('app.string.profile_blocked_users') })
          .onClick(() => this.onOpenRoute(ProfileRoute.BlockedUsers))
        MenuItem({ symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.doc_plaintext')), content: $r('app.string.legal_privacy_title') })
          .onClick(() => this.onOpenRoute(ProfileRoute.Privacy))
        MenuItem({ symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.doc_text')), content: $r('app.string.legal_terms_title') })
          .onClick(() => this.onOpenRoute(ProfileRoute.Terms))
        MenuItem({ symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.envelope')), content: $r('app.string.profile_contact') })
          .onClick(() => this.onOpenRoute(ProfileRoute.Contact))
        MenuItem({ symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.xmark_circle_fill')), content: $r('app.string.profile_sign_out') })
          .onClick(() => {
            this.confirmSignOut();
          })
        MenuItem({ symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.trash')), content: $r('app.string.profile_delete_account') })
          .onClick(() => {
            this.confirmDeleteAccount();
          })
      } else {
        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier(this.vm.isBlocked
            ? $r('sys.symbol.person_badge_checkmark')
            : $r('sys.symbol.xmark_circle_fill')),
          content: this.vm.isBlocked
            ? $r('app.string.common_unblock')
            : $r('app.string.profile_block_user')
        })
          .onClick(() => {
            this.confirmBlock();
          })
      }
    }
  }

  build() {
    Column() {
      // Title bar
      Row() {
        Text(this.isOwnProfile()
          ? Strings.get($r('app.string.profile_title'))
          : (this.vm.user?.displayName ?? Strings.get($r('app.string.profile_title'))))
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
        SymbolGlyph($r('sys.symbol.ellipsis_circle'))
          .fontSize(22)
          .fontColor([BSColor.textPrimary])
          .bindMenu(this.overflowMenu())
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 8, bottom: 8 })

      Scroll() {
        Column() {
          this.header()

          if (this.vm.user !== null && !this.vm.isBlocked) {
            this.musicTaste(this.vm.user!)
          }

          Divider()
            .strokeWidth(1)
            .color(BSColor.hairline)

          if (!this.vm.isBlocked) {
            this.dropsGrid()
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
    .bindSheet($$this.showEdit, this.editSheet(), {
      height: SheetSize.LARGE,
      dragBar: true,
      showClose: false
    })
    .bindSheet($$this.showDropDetail, this.dropSheet(), {
      height: SheetSize.LARGE,
      dragBar: true,
      showClose: false
    })
  }

  // MARK: - Header

  @Builder
  header() {
    Column({ space: 16 }) {
      Row({ space: 20 }) {
        // The local preview shows immediately after a photo save, so the UI
        // does not lag while the new server URL is fetched.
        Stack() {
          if (this.vm.editImagePreview !== null && this.vm.profileSaved) {
            Image(this.vm.editImagePreview)
              .width(AVATAR_SIZE)
              .height(AVATAR_SIZE)
              .objectFit(ImageFit.Cover)
              .borderRadius(AVATAR_SIZE / 2)
              .draggable(false)
          } else {
            AsyncImage({
              url: this.vm.user?.profileImageURL,
              side: AVATAR_SIZE,
              corner: AVATAR_SIZE / 2
            })
          }
        }
        .borderWidth(3)
        .borderColor(BSColor.accent)
        .borderRadius(AVATAR_SIZE / 2)

        Row() {
          this.statItem($r('app.string.profile_drops'), this.vm.user?.dropCount ?? 0)
          Divider()
            .vertical(true)
            .height(32)
            .color(BSColor.hairline)
          this.statItem($r('app.string.profile_friends'), this.vm.user?.friendCount ?? 0)
        }
        .backgroundColor(BSColor.surface)
        .borderRadius(BSRadius.MD)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .padding({ left: 20, right: 20 })

      Column({ space: 4 }) {
        Text(this.vm.user?.displayName ?? ' ')
          .fontSize(BSText.title3.size)
          .fontWeight(BSText.title3.weight)
          .fontFamily(BSText.title3.family)
          .fontColor(BSColor.textPrimary)
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(`@${this.vm.user?.username ?? ''}`)
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontColor(BSColor.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Start)
        if (this.vm.user?.bio !== undefined && this.vm.user!.bio!.length > 0) {
          Text(this.vm.user!.bio)
            .fontSize(14)
            .fontColor(BSColor.textPrimary)
            .width('100%')
            .textAlign(TextAlign.Start)
            .margin({ top: 2 })
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20 })

      this.actions()

      Divider()
        .strokeWidth(1)
        .color(BSColor.hairline)
    }
    .width('100%')
    .padding({ top: 16 })
  }

  @Builder
  statItem(label: ResourceStr, value: number) {
    Column({ space: 2 }) {
      Text(`${value}`)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor(BSColor.textPrimary)
      Text(label)
        .fontSize(BSText.micro.size)
        .fontWeight(BSText.micro.weight)
        .fontColor(BSColor.textSecondary)
        .letterSpacing(0.8)
        .textCase(TextCase.UpperCase)
    }
    .constraintSize({ minWidth: 72 })
    .padding({ top: 10, bottom: 10 })
  }

  @Builder
  actions() {
    if (this.isOwnProfile()) {
      Text($r('app.string.profile_edit'))
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(BSColor.accent)
        .textAlign(TextAlign.Center)
        .width('100%')
        .height(36)
        .backgroundColor(BSColor.accentSoft)
        .borderRadius(BSRadius.PILL)
        .margin({ left: 20, right: 20 })
        .onClick(() => {
          this.vm.prepareEdit();
          this.showEdit = true;
        })
    } else if (this.vm.user !== null) {
      if (this.vm.isBlocked) {
        Column({ space: 8 }) {
          Text($r('app.string.profile_blocked_notice'))
            .fontSize(13)
            .fontColor(BSColor.textSecondary)
          if (this.vm.isBlockLoading) {
            LoadingProgress()
              .width(22)
              .height(22)
              .color(BSColor.accent)
          } else {
            Text($r('app.string.common_unblock'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.textPrimary)
              .textAlign(TextAlign.Center)
              .width('100%')
              .height(36)
              .backgroundColor(BSColor.surface)
              .borderRadius(BSRadius.PILL)
              .onClick(() => {
                this.confirmBlock();
              })
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20 })
      } else {
        Row({ space: 10 }) {
          if (this.vm.user!.isFriend) {
            Text($r('app.string.profile_remove_friend'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.danger)
              .textAlign(TextAlign.Center)
              .layoutWeight(1)
              .height(36)
              .backgroundColor(BSColor.surface)
              .borderRadius(BSRadius.PILL)
              .onClick(() => {
                this.vm.removeFriend();
              })
            Text($r('app.string.profile_message'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.accent)
              .textAlign(TextAlign.Center)
              .layoutWeight(1)
              .height(36)
              .backgroundColor(BSColor.accentSoft)
              .borderRadius(BSRadius.PILL)
              .onClick(() => {
                this.openChat(this.vm.user!);
              })
          } else if (this.vm.user!.hasPendingRequest) {
            Text($r('app.string.profile_request_sent'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.textSecondary)
              .textAlign(TextAlign.Center)
              .layoutWeight(1)
              .height(36)
              .backgroundColor(BSColor.surface)
              .borderRadius(BSRadius.PILL)
          } else {
            Text($r('app.string.profile_add_friend'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.textInverse)
              .textAlign(TextAlign.Center)
              .layoutWeight(1)
              .height(36)
              .backgroundColor(BSColor.accent)
              .borderRadius(BSRadius.PILL)
              .onClick(() => {
                this.vm.addFriend();
              })
            Text($r('app.string.profile_send_message'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.accent)
              .textAlign(TextAlign.Center)
              .layoutWeight(1)
              .height(36)
              .backgroundColor(BSColor.accentSoft)
              .borderRadius(BSRadius.PILL)
              .onClick(() => {
                this.sendMessageRequest(this.vm.user!);
              })
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20 })
      }
    }
  }

  // MARK: - Music taste

  @Builder
  musicTaste(user: User) {
    if (this.editingTaste) {
      MusicTasteEditor({
        vm: this.vm,
        onCancel: () => {
          this.editingTaste = false;
        },
        onSave: () => {
          this.saveMusicTaste();
        }
      })
    } else {
      Column() {
        if (user.favoriteArtists.length > 0) {
          this.chipSection($r('app.string.profile_fav_artists'),
            user.favoriteArtists.map((a: Artist) => a.name),
            user.favoriteArtists.map((a: Artist) => a.imageURL))
        }
        if (user.favoriteTracks.length > 0) {
          this.chipSection($r('app.string.profile_fav_tracks'),
            user.favoriteTracks.map((s: Song) => s.title),
            user.favoriteTracks.map((s: Song) => s.albumArtURL))
        }
        if (this.isOwnProfile()) {
          Row({ space: 6 }) {
            SymbolGlyph(user.favoriteArtists.length > 0 || user.favoriteTracks.length > 0
              ? $r('sys.symbol.square_and_pencil')
              : $r('sys.symbol.plus'))
              .fontSize(14)
              .fontColor([BSColor.accent])
            Text(user.favoriteArtists.length > 0 || user.favoriteTracks.length > 0
              ? $r('app.string.profile_edit_music')
              : $r('app.string.profile_add_music'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.accent)
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 10, bottom: 10 })
          .onClick(() => {
            this.vm.prepareEdit();
            this.editingTaste = true;
          })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  chipSection(title: ResourceStr, names: string[], images: (string | undefined)[]) {
    Column({ space: 10 }) {
      Text(title)
        .fontSize(BSText.caption.size)
        .fontWeight(BSText.caption.weight)
        .fontColor(BSColor.textSecondary)
        .letterSpacing(1.2)
        .textCase(TextCase.UpperCase)
        .width('100%')
        .textAlign(TextAlign.Start)
        .padding({ left: 20, right: 20 })

      Scroll() {
        Row({ space: 8 }) {
          ForEach(names, (name: string, index: number) => {
            SummaryChip({ name: name, imageUrl: images[index] })
          }, (name: string) => name)
        }
        .padding({ left: 20, right: 20 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .align(Alignment.Start)
    }
    .width('100%')
    .padding({ top: 12, bottom: 12 })
  }

  // MARK: - Drops

  @Builder
  dropsGrid() {
    if (this.vm.isLoading && this.dropRows().length === 0) {
      LoadingProgress()
        .width(32)
        .height(32)
        .color(BSColor.accent)
        .margin(40)
    } else if (this.dropRows().length === 0) {
      Column({ space: 12 }) {
        SymbolGlyph($r('sys.symbol.waveform'))
          .fontSize(32)
          .fontColor([BSColor.textSecondary])
        Text($r('app.string.profile_no_drops'))
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontColor(BSColor.textSecondary)
      }
      .width('100%')
      .padding(40)
    } else {
      // Rows of three, built by hand: a scrolling Grid nested inside the page
      // Scroll would fight it for the gesture.
      Column({ space: 2 }) {
        ForEach(this.dropRows(), (row: Drop[], rowIndex: number) => {
          Row({ space: 2 }) {
            ForEach(row, (drop: Drop) => {
              this.dropCell(drop)
            }, (drop: Drop) => drop.id)
            // Keeps the last row's cells the same size as a full row's.
            ForEach(ProfileScreen.padding(row.length), (slot: number) => {
              Blank()
                .layoutWeight(1)
            }, (slot: number) => `pad_${rowIndex}_${slot}`)
          }
          .width('100%')
        }, (row: Drop[], rowIndex: number) => `row_${rowIndex}_${row[0].id}`)
      }
      .width('100%')
    }
  }

  private static padding(filled: number): number[] {
    const slots: number[] = [];
    for (let i = filled; i < COLUMNS; i++) {
      slots.push(i);
    }
    return slots;
  }

  @Builder
  dropCell(drop: Drop) {
    Stack({ alignContent: Alignment.Bottom }) {
      if (drop.albumArtUrl !== undefined) {
        Image(drop.albumArtUrl)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .draggable(false)
      }

      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 180,
          colors: [[Color.Transparent, 0.45], ['#A6000000', 1.0]]
        })

      Column({ space: 1 }) {
        Text(drop.trackName)
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(drop.artistName)
          .fontSize(9)
          .fontColor(Color.White)
          .opacity(0.8)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .width('100%')
      .padding(6)
    }
    .layoutWeight(1)
    .aspectRatio(1)
    .backgroundColor(BSColor.surfaceHigh)
    .clip(true)
    .onClick(() => {
      this.dropVm.openDetail(drop);
    })
  }
}
