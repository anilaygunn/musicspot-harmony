import { Artist, Song } from '../../../model/Song';
import { AppState } from '../../../viewmodel/AppState';
import { OnboardingViewModel } from '../../../viewmodel/OnboardingViewModel';
import { SummaryChip } from '../../component/MusicChip';
import { BSColor, BSText } from '../../theme/Theme';
import { StepFooter } from './StepFooter';

const AVATAR_SIZE: number = 80;

@ComponentV2
export struct SummaryStep {
  @Require @Param vm: OnboardingViewModel;
  @Require @Param appState: AppState;

  build() {
    Column() {
      Scroll() {
        Column() {
          Text($r('app.string.ob_summary_title'))
            .fontSize(BSText.title2.size)
            .fontWeight(BSText.title2.weight)
            .fontFamily(BSText.title2.family)
            .fontColor(BSColor.textPrimary)
            .margin({ top: 48, bottom: 32 })

          // Avatar with the accent ring — ready to drop in.
          Stack() {
            if (this.vm.avatarPreview !== null) {
              Image(this.vm.avatarPreview)
                .width('100%')
                .height('100%')
                .objectFit(ImageFit.Cover)
                .draggable(false)
            } else {
              SymbolGlyph($r('sys.symbol.person_fill'))
                .fontSize(28)
                .fontColor([BSColor.textTertiary])
            }
          }
          .width(AVATAR_SIZE)
          .height(AVATAR_SIZE)
          .backgroundColor(BSColor.surface)
          .borderRadius(AVATAR_SIZE / 2)
          .clip(true)
          .borderWidth(3)
          .borderColor(BSColor.accent)

          Text(this.vm.displayName)
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textPrimary)
            .margin({ top: 16 })

          Text(`@${this.vm.username}`)
            .fontSize(BSText.subhead.size)
            .fontWeight(BSText.subhead.weight)
            .fontColor(BSColor.textSecondary)
            .margin({ top: 2 })

          if (this.vm.bio.length > 0) {
            Text(this.vm.bio)
              .fontSize(14)
              .fontColor(BSColor.textSecondary)
              .textAlign(TextAlign.Center)
              .padding({ left: 40, right: 40 })
              .margin({ top: 6 })
          }

          Column({ space: 20 }) {
            if (this.vm.selectedArtists.length > 0) {
              Column({ space: 10 }) {
                Text($r('app.string.ob_artists_title'))
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(BSColor.textSecondary)
                  .width('100%')
                  .textAlign(TextAlign.Start)
                  .padding({ left: 24, right: 24 })
                Scroll() {
                  Row({ space: 8 }) {
                    ForEach(this.vm.selectedArtists, (artist: Artist) => {
                      SummaryChip({ name: artist.name, imageUrl: artist.imageURL })
                    }, (artist: Artist) => artist.id)
                  }
                  .padding({ left: 24, right: 24 })
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
                .align(Alignment.Start)
              }
            }

            if (this.vm.selectedSongs.length > 0) {
              Column({ space: 10 }) {
                Text($r('app.string.ob_tracks_title'))
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(BSColor.textSecondary)
                  .width('100%')
                  .textAlign(TextAlign.Start)
                  .padding({ left: 24, right: 24 })
                Scroll() {
                  Row({ space: 8 }) {
                    ForEach(this.vm.selectedSongs, (song: Song) => {
                      SummaryChip({ name: song.title, imageUrl: song.albumArtURL })
                    }, (song: Song) => song.id)
                  }
                  .padding({ left: 24, right: 24 })
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
                .align(Alignment.Start)
              }
            }
          }
          .width('100%')
          .margin({ top: 32 })

          if (this.vm.errorMessage !== null) {
            Text(this.vm.errorMessage)
              .fontSize(BSText.caption.size)
              .fontWeight(BSText.caption.weight)
              .fontColor(BSColor.danger)
              .textAlign(TextAlign.Center)
              .padding({ left: 24, right: 24 })
              .margin({ top: 16 })
          }
        }
        .width('100%')
        .padding({ bottom: 24 })
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      StepFooter({
        nextLabel: $r('app.string.ob_lets_go'),
        nextLoading: this.vm.isLoading,
        onBack: () => {
          this.vm.goToStep(3);
        },
        onNext: () => {
          this.vm.submitOnboarding(this.appState);
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
