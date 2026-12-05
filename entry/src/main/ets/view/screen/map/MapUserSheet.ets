import { BusinessError } from '@kit.BasicServicesKit';
import { Di } from '../../../di/Container';
import { AppEnv } from '../../../core/util/AppEnv';
import { Logger } from '../../../core/util/Logger';
import { Strings } from '../../../core/util/Strings';
import { Conversation } from '../../../model/Message';
import { MapUser } from '../../../model/Drop';
import { AsyncImage } from '../../component/AsyncImage';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';

/** Tapping someone's pin: who they are, what they are playing, and the actions. */
@ComponentV2
export struct MapUserSheet {
  @Require @Param mapUser: MapUser;
  @Event onClose: () => void = () => {
  };
  @Event onOpenChat: (conversation: Conversation) => void = () => {
  };
  @Event onOpenProfile: (userId: string) => void = () => {
  };
  @Event onBlock: () => void = () => {
  };

  @Local starting: boolean = false;

  private isFriend(): boolean {
    return this.mapUser.user.friendStatus === 'friends';
  }

  private async message(): Promise<void> {
    if (this.starting) {
      return;
    }
    this.starting = true;
    let conversation: Conversation | null = null;
    try {
      conversation = await Di.get().conversations.startConversation(this.mapUser.user.id);
    } catch (err) {
      Logger.warn(`startConversation failed: ${err}`);
    }
    this.starting = false;
    if (this.isFriend() && conversation !== null) {
      this.onOpenChat(conversation);
      return;
    }
    // Not friends yet: the message lands in their requests, so say so.
    this.getUIContext().showAlertDialog({
      title: $r('app.string.msg_request_sent_title'),
      message: Strings.format($r('app.string.msg_request_info'), this.mapUser.user.displayName),
      confirm: {
        value: $r('app.string.common_ok'),
        action: () => {
        }
      }
    });
  }

  private confirmBlock(): void {
    this.getUIContext().showAlertDialog({
      title: $r('app.string.profile_block_user'),
      message: Strings.format($r('app.string.block_confirm'), this.mapUser.user.displayName),
      primaryButton: {
        value: $r('app.string.common_block'),
        fontColor: BSColor.danger,
        action: () => {
          this.onBlock();
        }
      },
      secondaryButton: {
        value: $r('app.string.common_cancel'),
        action: () => {
        }
      }
    });
  }

  private openSpotify(link: string): void {
    AppEnv.context.openLink(link).catch((error: BusinessError) => {
      Logger.warn(`could not open the track link (${error.code})`);
    });
  }

  build() {
    Column() {
      Row() {
        Blank()
        SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
          .fontSize(20)
          .fontColor([BSColor.textSecondary])
          .onClick(() => this.onClose())
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12 })

      Scroll() {
        Column({ space: 20 }) {
          Column({ space: 10 }) {
            AsyncImage({ url: this.mapUser.user.profileImageURL, side: 80, corner: 40 })
            Text(this.mapUser.user.displayName)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(BSColor.textPrimary)
            Text(`@${this.mapUser.user.username}`)
              .fontSize(BSText.subhead.size)
              .fontWeight(BSText.subhead.weight)
              .fontColor(BSColor.textSecondary)
          }
          .onClick(() => this.onOpenProfile(this.mapUser.user.id))

          if (this.mapUser.currentDrop !== undefined) {
            Row({ space: 14 }) {
              AsyncImage({ url: this.mapUser.currentDrop!.song.albumArtURL, side: 54, corner: 8 })
              Column({ space: 3 }) {
                Text($r('app.string.map_listening_to'))
                  .fontSize(BSText.caption.size)
                  .fontWeight(BSText.caption.weight)
                  .fontColor(BSColor.textSecondary)
                  .width('100%')
                  .textAlign(TextAlign.Start)
                Text(this.mapUser.currentDrop!.song.title)
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(BSColor.textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .textAlign(TextAlign.Start)
                Text(this.mapUser.currentDrop!.song.artistName)
                  .fontSize(BSText.caption.size)
                  .fontWeight(BSText.caption.weight)
                  .fontColor(BSColor.textSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .textAlign(TextAlign.Start)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding(14)
            .backgroundColor(BSColor.surface)
            .borderRadius(BSRadius.MD)
            .margin({ left: 24, right: 24 })

            if (this.mapUser.currentDrop!.song.spotifyDeepLink !== undefined) {
              Row({ space: 8 }) {
                Image($r('app.media.spotify'))
                  .width(20)
                  .height(20)
                  .objectFit(ImageFit.Contain)
                  .draggable(false)
                Text($r('app.string.map_listen_spotify'))
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(BSColor.textPrimary)
              }
              .width('100%')
              .height(46)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(BSColor.surface)
              .borderRadius(BSRadius.PILL)
              .margin({ left: 24, right: 24 })
              .onClick(() => {
                this.openSpotify(this.mapUser.currentDrop!.song.spotifyDeepLink!);
              })
            }
          }

          Row({ space: 8 }) {
            if (this.starting) {
              LoadingProgress()
                .width(22)
                .height(22)
                .color(BSColor.accent)
            } else {
              SymbolGlyph($r('sys.symbol.message'))
                .fontSize(18)
                .fontColor([BSColor.accent])
              Text(this.isFriend()
                ? $r('app.string.profile_message')
                : $r('app.string.profile_send_message'))
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(BSColor.accent)
            }
          }
          .width('100%')
          .height(46)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(BSColor.accentSoft)
          .borderRadius(BSRadius.PILL)
          .margin({ left: 24, right: 24 })
          .onClick(() => {
            this.message();
          })

          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
              .fontSize(16)
              .fontColor([BSColor.danger])
            Text($r('app.string.profile_block_user'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.danger)
          }
          .width('100%')
          .height(44)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(BSColor.surface)
          .borderRadius(BSRadius.PILL)
          .margin({ left: 24, right: 24 })
          .onClick(() => {
            this.confirmBlock();
          })
        }
        .width('100%')
        .padding({ top: 12, bottom: 24 })
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
