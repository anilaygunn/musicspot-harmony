import { Artist, Song } from '../../../model/Song';
import { ProfileViewModel } from '../../../viewmodel/ProfileViewModel';
import { AsyncImage } from '../../component/AsyncImage';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';

const MAX_FAVORITES: number = 3;
const MAX_RESULTS: number = 4;

/**
 * Taste editing, inline on the profile rather than in a sheet — the same place
 * the chips are read, so the edit never loses its context.
 */
@ComponentV2
export struct MusicTasteEditor {
  @Require @Param vm: ProfileViewModel;
  @Event onCancel: () => void = () => {
  };
  @Event onSave: () => void = () => {
  };

  /** Mirrors: the ViewModel clears both queries when an item is picked. */
  @Local artistQuery: string = '';
  @Local trackQuery: string = '';

  @Monitor('vm.artistSearchQuery')
  onArtistQuery(): void {
    if (this.artistQuery !== this.vm.artistSearchQuery) {
      this.artistQuery = this.vm.artistSearchQuery;
    }
  }

  @Monitor('vm.trackSearchQuery')
  onTrackQuery(): void {
    if (this.trackQuery !== this.vm.trackSearchQuery) {
      this.trackQuery = this.vm.trackSearchQuery;
    }
  }

  build() {
    Column() {
      // Header — the spinner sits on the hidden Save label so Cancel cannot
      // shift sideways while the save runs.
      Row() {
        Text($r('app.string.profile_music_taste'))
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
        Text($r('app.string.common_cancel'))
          .fontSize(14)
          .fontColor(BSColor.textSecondary)
          .onClick(() => this.onCancel())
        Stack() {
          Text($r('app.string.common_save'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.accent)
            .opacity(this.vm.isSavingProfile ? 0 : 1)
          if (this.vm.isSavingProfile) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color(BSColor.accent)
          }
        }
        .margin({ left: 12 })
        .onClick(() => {
          if (!this.vm.isSavingProfile) {
            this.onSave();
          }
        })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 14, bottom: 12 })

      if (this.vm.errorMessage !== null) {
        Text(this.vm.errorMessage)
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.danger)
          .width('100%')
          .textAlign(TextAlign.Start)
          .padding({ left: 20, right: 20, bottom: 8 })
      }

      this.artistsSection()

      Divider()
        .strokeWidth(1)
        .color(BSColor.hairline)
        .padding({ left: 20, right: 20 })

      this.tracksSection()
    }
    .width('100%')
    .backgroundColor(BSColor.bgPrimary)
  }

  @Builder
  artistsSection() {
    Column({ space: 8 }) {
      Text($r('app.string.profile_artists'))
        .fontSize(BSText.caption.size)
        .fontWeight(BSText.caption.weight)
        .fontColor(BSColor.textSecondary)
        .width('100%')
        .textAlign(TextAlign.Start)
        .padding({ left: 20, right: 20 })

      if (this.vm.editArtists.length > 0) {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.vm.editArtists, (artist: Artist) => {
              this.editChip(artist.name, artist.imageURL, 12, () => {
                this.vm.removeEditArtist(artist.id);
              })
            }, (artist: Artist) => artist.id)
          }
          .padding({ left: 20, right: 20 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        .align(Alignment.Start)
      }

      // At the cap the search is hidden rather than showing results that would
      // do nothing on tap.
      if (this.vm.editArtists.length < MAX_FAVORITES) {
        this.searchBox($r('app.string.profile_search_artists'), this.artistQuery,
          (value: string) => {
            this.vm.artistSearchQuery = value;
            this.vm.searchArtistsForEdit();
          })

        if (this.vm.isSearchingArtists) {
          this.spinnerRow()
        } else {
          ForEach(this.vm.artistSearchResults.slice(0, MAX_RESULTS), (artist: Artist) => {
            Column() {
              Row({ space: 12 }) {
                AsyncImage({ url: artist.imageURL, side: 36, corner: 18 })
                Text(artist.name)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(BSColor.textPrimary)
                  .layoutWeight(1)
                  .textAlign(TextAlign.Start)
                if (this.vm.editArtists.some((a: Artist) => a.id === artist.id)) {
                  SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
                    .fontSize(18)
                    .fontColor([BSColor.textSecondary])
                }
              }
              .width('100%')
              .padding({ left: 20, right: 20, top: 8, bottom: 8 })
              Divider()
                .strokeWidth(1)
                .color(BSColor.hairline)
                .padding({ left: 68 })
            }
            .onClick(() => {
              this.vm.addEditArtist(artist);
            })
          }, (artist: Artist) => artist.id)
        }
      }
    }
    .width('100%')
    .padding({ bottom: 16 })
  }

  @Builder
  tracksSection() {
    Column({ space: 8 }) {
      Text($r('app.string.profile_tracks'))
        .fontSize(BSText.caption.size)
        .fontWeight(BSText.caption.weight)
        .fontColor(BSColor.textSecondary)
        .width('100%')
        .textAlign(TextAlign.Start)
        .padding({ left: 20, right: 20, top: 16 })

      if (this.vm.editTracks.length > 0) {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.vm.editTracks, (track: Song) => {
              this.editChip(track.title, track.albumArtURL, 4, () => {
                this.vm.removeEditTrack(track.id);
              })
            }, (track: Song) => track.id)
          }
          .padding({ left: 20, right: 20 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        .align(Alignment.Start)
      }

      if (this.vm.editTracks.length < MAX_FAVORITES) {
        this.searchBox($r('app.string.profile_search_tracks'), this.trackQuery,
          (value: string) => {
            this.vm.trackSearchQuery = value;
            this.vm.searchTracksForEdit();
          })

        if (this.vm.isSearchingTracks) {
          this.spinnerRow()
        } else {
          ForEach(this.vm.trackSearchResults.slice(0, MAX_RESULTS), (track: Song) => {
            Column() {
              Row({ space: 12 }) {
                AsyncImage({ url: track.albumArtURL, side: 36, corner: 6 })
                Column({ space: 2 }) {
                  Text(track.title)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(BSColor.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                    .textAlign(TextAlign.Start)
                  Text(track.artistName)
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
                if (this.vm.editTracks.some((s: Song) => s.id === track.id)) {
                  SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
                    .fontSize(18)
                    .fontColor([BSColor.textSecondary])
                }
              }
              .width('100%')
              .padding({ left: 20, right: 20, top: 8, bottom: 8 })
              Divider()
                .strokeWidth(1)
                .color(BSColor.hairline)
                .padding({ left: 68 })
            }
            .onClick(() => {
              this.vm.addEditTrack(track);
            })
          }, (track: Song) => track.id)
        }
      }
    }
    .width('100%')
    .padding({ bottom: 16 })
  }

  @Builder
  editChip(label: string, imageUrl: string | undefined, corner: number, onRemove: () => void) {
    Row({ space: 6 }) {
      AsyncImage({ url: imageUrl, side: 24, corner: corner })
      Text(label)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(BSColor.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: 140 })
      SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
        .fontSize(14)
        .fontColor([BSColor.textSecondary])
        .onClick(() => onRemove())
    }
    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
    .backgroundColor(BSColor.accentSoft)
    .borderRadius(BSRadius.PILL)
  }

  @Builder
  searchBox(placeholder: ResourceStr, value: string, onInput: (text: string) => void) {
    Row({ space: 10 }) {
      SymbolGlyph($r('sys.symbol.magnifyingglass'))
        .fontSize(15)
        .fontColor([BSColor.textSecondary])
      TextInput({ text: value, placeholder: placeholder })
        .fontSize(BSText.body.size)
        .fontColor(BSColor.textPrimary)
        .placeholderColor(BSColor.textTertiary)
        .backgroundColor(Color.Transparent)
        .borderRadius(0)
        .padding(0)
        .layoutWeight(1)
        .onChange((text: string) => onInput(text))
    }
    .width('100%')
    .height(40)
    .padding({ left: 14, right: 14 })
    .backgroundColor(BSColor.surface)
    .borderRadius(BSRadius.SM)
    .margin({ left: 20, right: 20 })
  }

  @Builder
  spinnerRow() {
    Row() {
      LoadingProgress()
        .width(22)
        .height(22)
        .color(BSColor.accent)
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ top: 4, bottom: 4 })
  }
}
