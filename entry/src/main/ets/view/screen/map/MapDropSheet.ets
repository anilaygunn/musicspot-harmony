import { Di } from '../../../di/Container';
import { DateUtil } from '../../../core/util/DateUtil';
import { Logger } from '../../../core/util/Logger';
import { Strings } from '../../../core/util/Strings';
import { Drop } from '../../../model/Drop';
import { Conversation } from '../../../model/Message';
import { AsyncImage } from '../../component/AsyncImage';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';

/** White at various opacities — this sheet is dark whatever the system theme. */
const INK: string = '#FFFFFF';
const INK_70: string = '#B3FFFFFF';
const INK_50: string = '#80FFFFFF';
const INK_30: string = '#4DFFFFFF';
const INK_15: string = '#26FFFFFF';
const INK_12: string = '#1FFFFFFF';
const SCRIM: string = '#B8000000';

/**
 * A drop tapped on the map. Deliberately dark and tinted by the album art —
 * the one screen in the app that leaves the paper theme behind.
 */
@ComponentV2
export struct MapDropSheet {
  @Require @Param drop: Drop;
  @Param isOwnDrop: boolean = false;
  /** "friends" | "request_sent" | "request_received" | undefined */
  @Param friendStatus: string | undefined = undefined;
  @Event onClose: () => void = () => {
  };
  @Event onOpenChat: (conversation: Conversation) => void = () => {
  };
  @Event onOpenProfile: (userId: string) => void = () => {
  };

  @Local starting: boolean = false;

  private isFriend(): boolean {
    return this.friendStatus === 'friends';
  }

  private async message(): Promise<void> {
    if (this.starting) {
      return;
    }
    this.starting = true;
    let conversation: Conversation | null = null;
    try {
      conversation = await Di.get().conversations.startConversation(this.drop.user.id);
    } catch (err) {
      Logger.warn(`startConversation failed: ${err}`);
    }
    this.starting = false;
    if (this.isFriend() && conversation !== null) {
      this.onOpenChat(conversation);
      return;
    }
    this.getUIContext().showAlertDialog({
      title: $r('app.string.msg_request_sent_title'),
      message: Strings.format($r('app.string.msg_request_info'), this.drop.user.displayName),
      confirm: {
        value: $r('app.string.common_ok'),
        action: () => {
        }
      }
    });
  }

  build() {
    Stack() {
      // Blurred album art behind everything, then a heavy scrim.
      if (this.drop.song.albumArtURL !== undefined) {
        Image(this.drop.song.albumArtURL)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .scale({ x: 1.3, y: 1.3 })
          .blur(30)
          .draggable(false)
      }
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(SCRIM)

      Scroll() {
        Column() {
          // Song header with the close button in the corner.
          Stack({ alignContent: Alignment.TopEnd }) {
            Row({ space: 14 }) {
              AsyncImage({ url: this.drop.song.albumArtURL, side: 64, corner: 10 })
              Column({ space: 5 }) {
                Text(this.drop.song.title)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(INK)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .textAlign(TextAlign.Start)
                Text(this.drop.song.artistName)
                  .fontSize(13)
                  .fontColor(INK_70)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .textAlign(TextAlign.Start)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding({ left: 20, right: 20, top: 28, bottom: 20 })

            SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
              .fontSize(26)
              .fontColor([INK_50])
              .padding(14)
              .onClick(() => this.onClose())
          }
          .width('100%')

          // Who dropped it — tapping goes to their profile.
          Row({ space: 12 }) {
            AsyncImage({ url: this.drop.user.profileImageURL, side: 38, corner: 19 })
            Column({ space: 3 }) {
              Text(this.drop.user.displayName)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(INK)
                .width('100%')
                .textAlign(TextAlign.Start)
              Row({ space: 4 }) {
                Text(`@${this.drop.user.username}`)
                  .fontSize(BSText.caption.size)
                  .fontColor(INK_50)
                Text('·')
                  .fontSize(BSText.caption.size)
                  .fontColor(INK_30)
                Text(DateUtil.timeAgo(this.drop.createdAt))
                  .fontSize(BSText.caption.size)
                  .fontColor(INK_50)
              }
              .width('100%')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(13)
              .fontColor([INK_30])
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 16, bottom: 16 })
          .onClick(() => this.onOpenProfile(this.drop.user.id))

          if (this.drop.note !== undefined && this.drop.note.length > 0) {
            Divider()
              .strokeWidth(1)
              .color(INK_15)
            Text(this.drop.note)
              .fontSize(14)
              .fontColor(INK_70)
              .width('100%')
              .textAlign(TextAlign.Start)
              .padding({ left: 20, right: 20, top: 14, bottom: 14 })
          }

          if (this.drop.imageUrl !== undefined) {
            Divider()
              .strokeWidth(1)
              .color(INK_15)
            Image(this.drop.imageUrl)
              .width('100%')
              .constraintSize({ maxHeight: 320 })
              .objectFit(ImageFit.Contain)
              .borderRadius(12)
              .draggable(false)
              .margin({ left: 16, right: 16, top: 12, bottom: 12 })
          }

          Divider()
            .strokeWidth(1)
            .color(INK_15)

          // Nothing to do on your own drop.
          if (!this.isOwnDrop) {
            Row({ space: 8 }) {
              if (this.starting) {
                LoadingProgress()
                  .width(22)
                  .height(22)
                  .color(INK)
              } else {
                SymbolGlyph($r('sys.symbol.message'))
                  .fontSize(16)
                  .fontColor([INK])
                Text(this.isFriend()
                  ? $r('app.string.profile_message')
                  : $r('app.string.profile_send_message'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(INK)
              }
            }
            .width('100%')
            .height(46)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(INK_12)
            .borderRadius(23)
            .margin({ left: 20, right: 20, top: 14, bottom: 14 })
            .onClick(() => {
              this.message();
            })
          }
        }
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .clip(true)
    .borderRadius({ topLeft: BSRadius.SHEET, topRight: BSRadius.SHEET })
  }
}
