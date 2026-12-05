import { Artist } from '../../../model/Song';
import { OnboardingViewModel } from '../../../viewmodel/OnboardingViewModel';
import { MusicChip } from '../../component/MusicChip';
import { MusicResultRow } from '../../component/MusicResultRow';
import { SearchField } from '../../component/SearchField';
import { BSColor, BSText } from '../../theme/Theme';
import { StepFooter } from './StepFooter';

const MAX_RESULTS: number = 5;

@ComponentV2
export struct ArtistsStep {
  @Require @Param vm: OnboardingViewModel;

  build() {
    Column() {
      Scroll() {
        Column({ space: 14 }) {
          Column({ space: 8 }) {
            Text($r('app.string.ob_artists_title'))
              .fontSize(BSText.title2.size)
              .fontWeight(BSText.title2.weight)
              .fontFamily(BSText.title2.family)
              .fontColor(BSColor.textPrimary)
              .width('100%')
              .textAlign(TextAlign.Start)
            Text($r('app.string.ob_artists_subtitle'))
              .fontSize(BSText.subhead.size)
              .fontWeight(BSText.subhead.weight)
              .fontColor(BSColor.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Start)
          }
          .width('100%')
          .padding({ left: 24, right: 24 })
          .margin({ top: 48, bottom: 22 })

          // Picked artists ride along the top and can be dropped again.
          if (this.vm.selectedArtists.length > 0) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.vm.selectedArtists, (artist: Artist) => {
                  MusicChip({
                    name: artist.name,
                    imageUrl: artist.imageURL,
                    onRemove: () => {
                      this.vm.toggleArtist(artist);
                    }
                  })
                }, (artist: Artist) => artist.id)
              }
              .padding({ left: 24, right: 24 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            .align(Alignment.Start)
          }

          SearchField({
            placeholder: $r('app.string.ob_search_artists'),
            text: this.vm.artistSearchQuery,
            onTextChange: (value: string) => {
              this.vm.artistSearchQuery = value;
              this.vm.searchArtists();
            }
          })
            .margin({ left: 24, right: 24 })

          if (this.vm.isSearchingArtists) {
            LoadingProgress()
              .width(28)
              .height(28)
              .color(BSColor.accent)
              .margin({ left: 24 })
          } else {
            ForEach(this.vm.artistResults.slice(0, MAX_RESULTS), (artist: Artist) => {
              MusicResultRow({
                imageUrl: artist.imageURL,
                title: artist.name,
                circular: true,
                selected: this.vm.selectedArtists.some((a: Artist) => a.id === artist.id),
                onTap: () => {
                  this.vm.toggleArtist(artist);
                }
              })
            }, (artist: Artist) => artist.id)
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
          this.vm.goToStep(1);
        },
        onNext: () => {
          this.vm.goToStep(3);
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
