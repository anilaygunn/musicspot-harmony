import { Song } from '../../../model/Song';
import { OnboardingViewModel } from '../../../viewmodel/OnboardingViewModel';
import { MusicChip } from '../../component/MusicChip';
import { MusicResultRow } from '../../component/MusicResultRow';
import { SearchField } from '../../component/SearchField';
import { BSColor, BSText } from '../../theme/Theme';
import { StepFooter } from './StepFooter';

const MAX_RESULTS: number = 5;

@ComponentV2
export struct TracksStep {
  @Require @Param vm: OnboardingViewModel;

  build() {
    Column() {
      Scroll() {
        Column({ space: 14 }) {
          Column({ space: 8 }) {
            Text($r('app.string.ob_tracks_title'))
              .fontSize(BSText.title2.size)
              .fontWeight(BSText.title2.weight)
              .fontFamily(BSText.title2.family)
              .fontColor(BSColor.textPrimary)
              .width('100%')
              .textAlign(TextAlign.Start)
            Text($r('app.string.ob_tracks_subtitle'))
              .fontSize(BSText.subhead.size)
              .fontWeight(BSText.subhead.weight)
              .fontColor(BSColor.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Start)
          }
          .width('100%')
          .padding({ left: 24, right: 24 })
          .margin({ top: 48, bottom: 22 })

          if (this.vm.selectedSongs.length > 0) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.vm.selectedSongs, (song: Song) => {
                  MusicChip({
                    name: song.title,
                    imageUrl: song.albumArtURL,
                    onRemove: () => {
                      this.vm.toggleSong(song);
                    }
                  })
                }, (song: Song) => song.id)
              }
              .padding({ left: 24, right: 24 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            .align(Alignment.Start)
          }

          SearchField({
            placeholder: $r('app.string.ob_search_tracks'),
            text: this.vm.musicSearchQuery,
            onTextChange: (value: string) => {
              this.vm.musicSearchQuery = value;
              this.vm.searchMusic();
            }
          })
            .margin({ left: 24, right: 24 })

          if (this.vm.isSearchingMusic) {
            LoadingProgress()
              .width(28)
              .height(28)
              .color(BSColor.accent)
              .margin({ left: 24 })
          } else {
            ForEach(this.vm.musicResults.slice(0, MAX_RESULTS), (song: Song) => {
              MusicResultRow({
                imageUrl: song.albumArtURL,
                title: song.title,
                subtitle: song.artistName,
                selected: this.vm.selectedSongs.some((s: Song) => s.id === song.id),
                onTap: () => {
                  this.vm.toggleSong(song);
                }
              })
            }, (song: Song) => song.id)
          }

          if (this.vm.errorMessage !== null) {
            Text(this.vm.errorMessage)
              .fontSize(BSText.caption.size)
              .fontWeight(BSText.caption.weight)
              .fontColor(BSColor.danger)
              .padding({ left: 24, right: 24 })
              .margin({ top: 16 })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ bottom: 24 })
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      StepFooter({
        nextLabel: $r('app.string.common_next'),
        onBack: () => {
          this.vm.goToStep(2);
        },
        onNext: () => {
          this.vm.goToStep(4);
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
