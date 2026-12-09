import { BusinessError } from '@kit.BasicServicesKit';
import { AppEnv } from '../../core/util/AppEnv';
import { DateUtil } from '../../core/util/DateUtil';
import { Logger } from '../../core/util/Logger';
import { Drop } from '../../model/Drop';
import { ReportTargetType } from '../../repository/ReportRepository';
import { ReportSheet } from '../screen/ReportSheet';
import { AsyncImage } from './AsyncImage';
import { BSColor, BSRadius, BSText } from '../theme/Theme';

/** Left gutter that keeps the note and the action row under the content column. */
const CONTENT_INSET: number = 56;
const HEART_PEAK: number = 1.35;
const BOUNCE_MS: number = 150;

/**
 * One feed drop: who dropped it, the song, an optional note and photo, then
 * like / comment / listen / report.
 *
 * `drop` is an @ObservedV2 model, so the like and comment counters update in
 * place when the ViewModel mutates them optimistically — nothing here needs to
 * copy or re-fetch anything.
 */
@ComponentV2
export struct DropCard {
  @Require @Param drop: Drop;
  @Event onLike: () => void = () => {
  };
  @Event onComment: () => void = () => {
  };
  @Event onTap: () => void = () => {
  };
  @Event onProfileTap: () => void = () => {
  };

  @Local heartScale: number = 1;
  @Local showReport: boolean = false;

  @Builder
  reportSheet() {
    ReportSheet({
      targetType: ReportTargetType.Drop,
      targetId: this.drop.id,
      onClose: () => {
        this.showReport = false;
      }
    })
  }

  private likeWithBounce(): void {
    this.getUIContext().animateTo({ duration: BOUNCE_MS, curve: Curve.Sharp }, () => {
      this.heartScale = HEART_PEAK;
    });
    setTimeout(() => {
      this.getUIContext().animateTo({ duration: BOUNCE_MS, curve: Curve.Sharp }, () => {
        this.heartScale = 1;
      });
    }, BOUNCE_MS);
    this.onLike();
  }

  /** Opens the track in whatever handles the link — Spotify, or a browser. */
  private openSpotify(link: string): void {
    AppEnv.context.openLink(link).catch((error: BusinessError) => {
      Logger.warn(`could not open the track link (${error.code})`);
    });
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        AsyncImage({ url: this.drop.user.profileImageURL, side: 44, corner: 22 })
          .onClick(() => this.onProfileTap())

        Column({ space: 10 }) {
          // Header — a tap here goes to the profile, not the drop.
          Column({ space: 2 }) {
            Text(this.drop.user.displayName)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.textPrimary)
              .width('100%')
              .textAlign(TextAlign.Start)
            Row({ space: 6 }) {
              Text(`@${this.drop.user.username}`)
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
              Text('·')
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
              Text(DateUtil.timeAgo(this.drop.createdAt))
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
            }
            .width('100%')
          }
          .width('100%')
          .onClick(() => this.onProfileTap())

          // Song card
          Row({ space: 12 }) {
            AsyncImage({ url: this.drop.song.albumArtURL, side: 52, corner: 8 })

            Column({ space: 3 }) {
              Text(this.drop.song.title)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(BSColor.textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
                .textAlign(TextAlign.Start)
              Text(this.drop.song.artistName)
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
                .textAlign(TextAlign.Start)
              if (this.drop.locationName !== undefined) {
                Row({ space: 3 }) {
                  SymbolGlyph($r('sys.symbol.map'))
                    .fontSize(10)
                    .fontColor([BSColor.accent])
                  Text(this.drop.locationName)
                    .fontSize(BSText.micro.size)
                    .fontWeight(BSText.micro.weight)
                    .fontColor(BSColor.accent)
                }
                .width('100%')
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding(10)
          .backgroundColor(BSColor.surfaceHigh)
          .opacity(0.99)
          .borderRadius(BSRadius.SM)
          .onClick(() => this.onTap())
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (this.drop.note !== undefined && this.drop.note.length > 0) {
        Text(this.drop.note)
          .fontSize(14)
          .fontColor(BSColor.textPrimary)
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
          .padding({ left: CONTENT_INSET })
          .margin({ top: 10 })
          .onClick(() => this.onTap())
      }

      // The photo spans the whole card, so the avatar column does not shift it.
      if (this.drop.imageUrl !== undefined) {
        Image(this.drop.imageUrl)
          .width('100%')
          .constraintSize({ maxHeight: 300 })
          .objectFit(ImageFit.Contain)
          .borderRadius(BSRadius.MD)
          .draggable(false)
          .margin({ top: 10 })
          .onClick(() => this.onTap())
      }

      Row({ space: 20 }) {
        Row({ space: 5 }) {
          SymbolGlyph(this.drop.isLiked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
            .fontSize(16)
            .fontColor([this.drop.isLiked ? BSColor.danger : BSColor.textSecondary])
            .scale({ x: this.heartScale, y: this.heartScale })
          Text(`${this.drop.likeCount}`)
            .fontSize(13)
            .fontColor(BSColor.textSecondary)
            .constraintSize({ minWidth: 22 })
            .textAlign(TextAlign.Start)
        }
        .onClick(() => {
          this.likeWithBounce();
        })

        Row({ space: 5 }) {
          SymbolGlyph($r('sys.symbol.message'))
            .fontSize(16)
            .fontColor([BSColor.textSecondary])
          Text(`${this.drop.commentCount}`)
            .fontSize(13)
            .fontColor(BSColor.textSecondary)
            .constraintSize({ minWidth: 22 })
            .textAlign(TextAlign.Start)
        }
        .onClick(() => this.onComment())

        Blank()

        if (this.drop.song.spotifyDeepLink !== undefined) {
          Image($r('app.media.spotify'))
            .width(20)
            .height(20)
            .objectFit(ImageFit.Contain)
            .draggable(false)
            .onClick(() => {
              this.openSpotify(this.drop.song.spotifyDeepLink!);
            })
        }

        SymbolGlyph($r('sys.symbol.flag'))
          .fontSize(15)
          .fontColor([BSColor.textSecondary])
          .onClick(() => {
            this.showReport = true;
          })
      }
      .width('100%')
      .padding({ left: CONTENT_INSET })
      .margin({ top: 10 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(16)
    .backgroundColor(BSColor.surface)
    .borderRadius(BSRadius.LG)
    .bindSheet($$this.showReport, this.reportSheet(), {
      height: SheetSize.FIT_CONTENT,
      showClose: false
    })
  }
}
