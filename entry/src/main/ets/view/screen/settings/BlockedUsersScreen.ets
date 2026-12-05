import { Di } from '../../../di/Container';
import { AppEvent, EventBus } from '../../../core/events/EventBus';
import { ApiError } from '../../../core/net/ApiError';
import { User } from '../../../model/User';
import { AppState } from '../../../viewmodel/AppState';
import { PersonIdentity } from '../../component/PersonIdentity';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';

/**
 * The block list lives on AppState: unblocking here only fires the event, and
 * AppState's own observer removes the row and rewrites the cache.
 */
@ComponentV2
export struct BlockedUsersScreen {
  @Require @Param appState: AppState;
  @Event onBack: () => void = () => {
  };

  @Local unblockingId: string | null = null;

  aboutToAppear(): void {
    this.appState.refreshBlockedUsers();
  }

  private async unblock(user: User): Promise<void> {
    this.unblockingId = user.id;
    try {
      await Di.get().users.unblockUser(user.id);
      EventBus.emit(AppEvent.UserDidUnblock, { userId: user.id });
    } catch (err) {
      this.getUIContext().showAlertDialog({
        title: $r('app.string.common_error'),
        message: ApiError.describe(err),
        confirm: {
          value: $r('app.string.common_ok'),
          action: () => {
          }
        }
      });
    }
    this.unblockingId = null;
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor([BSColor.textPrimary])
          .width(32)
          .height(32)
          .onClick(() => this.onBack())
        Text($r('app.string.profile_blocked_users'))
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
      }
      .width('100%')
      .padding({ left: 12, right: 16, top: 8, bottom: 8 })

      if (this.appState.blockedUsers.length === 0) {
        Column({ space: 16 }) {
          SymbolGlyph($r('sys.symbol.person_2'))
            .fontSize(48)
            .fontColor([BSColor.textSecondary])
          Text($r('app.string.blocked_empty_title'))
            .fontSize(BSText.title3.size)
            .fontWeight(BSText.title3.weight)
            .fontFamily(BSText.title3.family)
            .fontColor(BSColor.textPrimary)
          Text($r('app.string.blocked_empty_body'))
            .fontSize(BSText.subhead.size)
            .fontWeight(BSText.subhead.weight)
            .fontColor(BSColor.textSecondary)
            .textAlign(TextAlign.Center)
            .padding({ left: 40, right: 40 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List() {
          ForEach(this.appState.blockedUsers, (user: User) => {
            ListItem() {
              Row({ space: 12 }) {
                PersonIdentity({
                  displayName: user.displayName,
                  username: user.username,
                  imageUrl: user.profileImageURL,
                  side: 44
                })
                if (this.unblockingId === user.id) {
                  LoadingProgress()
                    .width(20)
                    .height(20)
                    .color(BSColor.accent)
                } else {
                  Text($r('app.string.common_unblock'))
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(BSColor.textPrimary)
                    .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                    .backgroundColor(BSColor.surface)
                    .borderRadius(8)
                    .onClick(() => {
                      this.unblock(user);
                    })
                }
              }
              .width('100%')
              .padding({ top: 6, bottom: 6 })
            }
          }, (user: User) => user.id)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
