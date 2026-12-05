import { image } from '@kit.ImageKit';
import { Di } from '../../../di/Container';
import { Song } from '../../../model/Song';
import { MapViewModel } from '../../../viewmodel/MapViewModel';
import { BSPrimaryButton, BSSecondaryButton } from '../../component/BSButton';
import { AsyncImage } from '../../component/AsyncImage';
import { BopTextEditor } from '../../component/BopTextField';
import { SongRow } from '../../component/SongRow';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';
import { PhotoEditorScreen } from '../photo/PhotoEditorScreen';

const NOTE_MAX: number = 280;

/** Pick a song, optionally add a photo and a note, then drop it where you are. */
@ComponentV2
export struct DropSongSheet {
  @Require @Param vm: MapViewModel;
  @Event onClose: () => void = () => {
  };

  /** Mirror: clearDropSearch() empties the query in the ViewModel. */
  @Local query: string = '';
  /** While set, the editor takes over this sheet. */
  @Local pendingPhoto: image.PixelMap | null = null;
  /** Drop photos keep their own shape, so the crop frame follows the source. */
  @Local pendingAspect: number = 1;

  aboutToAppear(): void {
    this.vm.loadTrendingTracks();
  }

  @Monitor('vm.dropSearchQuery')
  onQueryChanged(): void {
    if (this.query !== this.vm.dropSearchQuery) {
      this.query = this.vm.dropSearchQuery;
    }
  }

  private async addFromLibrary(): Promise<void> {
    this.offerToEditor(await Di.get().photos.pickImage());
  }

  private async addFromCamera(): Promise<void> {
    this.offerToEditor(await Di.get().photos.takePhoto());
  }

  private offerToEditor(picked: image.PixelMap | null): void {
    if (picked === null) {
      return;
    }
    try {
      const size: image.Size = picked.getImageInfoSync().size;
      this.pendingAspect = size.height > 0 ? size.width / size.height : 1;
    } catch (err) {
      this.pendingAspect = 1;
    }
    this.pendingPhoto = picked;
  }

  build() {
    if (this.pendingPhoto !== null) {
      PhotoEditorScreen({
        source: this.pendingPhoto,
        aspect: this.pendingAspect,
        onDone: (edited: image.PixelMap) => {
          this.pendingPhoto = null;
          this.vm.setDropImage(edited);
        },
        onCancel: () => {
          this.pendingPhoto = null;
        }
      })
    } else {
      this.flow()
    }
  }

  @Builder
  flow() {
    Column() {
      Row() {
        Text($r('app.string.common_cancel'))
          .fontSize(BSText.body.size)
          .fontColor(BSColor.accent)
          .onClick(() => this.onClose())
        Text($r('app.string.map_drop_a_song'))
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        // Keeps the title centred against the Cancel label.
        Text('')
          .width(50)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 8 })

      if (this.vm.dropSelectedSong === null) {
        this.pickSong()
      } else {
        this.confirmDrop(this.vm.dropSelectedSong!)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }

  // MARK: - Pick

  @Builder
  pickSong() {
    Column() {
      Row({ space: 10 }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(15)
          .fontColor([BSColor.textSecondary])
        TextInput({ text: $$this.query, placeholder: $r('app.string.map_search_song') })
          .fontSize(BSText.body.size)
          .fontColor(BSColor.textPrimary)
          .placeholderColor(BSColor.textTertiary)
          .backgroundColor(Color.Transparent)
          .borderRadius(0)
          .padding(0)
          .layoutWeight(1)
          .onChange((value: string) => {
            this.vm.dropSearchQuery = value;
            this.vm.searchForDrop();
          })
        if (this.query.length > 0) {
          SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
            .fontSize(16)
            .fontColor([BSColor.textSecondary])
            .onClick(() => {
              this.vm.clearDropSearch();
            })
        }
      }
      .width('100%')
      .height(46)
      .padding({ left: 14, right: 14 })
      .backgroundColor(BSColor.surface)
      .borderRadius(BSRadius.SM)
      .margin({ left: 20, right: 20, top: 8, bottom: 8 })

      if (this.vm.isSearchingDrop) {
        this.centred()
      } else if (this.vm.dropSearchResults.length > 0) {
        this.songList(this.vm.dropSearchResults)
      } else if (this.query.length > 0) {
        Column({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.magnifyingglass'))
            .fontSize(32)
            .fontColor([BSColor.textSecondary])
          Text($r('app.string.map_no_results'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textSecondary)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Column() {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.music_note_list'))
              .fontSize(13)
              .fontColor([BSColor.textSecondary])
            Text($r('app.string.map_top50'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.textSecondary)
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 8, bottom: 8 })

          if (this.vm.isLoadingTrending) {
            this.centred()
          } else if (this.vm.errorMessage !== null) {
            Column({ space: 8 }) {
              SymbolGlyph($r('sys.symbol.exclamationmark_triangle'))
                .fontSize(28)
                .fontColor([BSColor.textSecondary])
              Text(this.vm.errorMessage)
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
                .textAlign(TextAlign.Center)
              Text($r('app.string.common_try_again'))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(BSColor.accent)
                .onClick(() => {
                  this.vm.errorMessage = null;
                  this.vm.trendingTracks = [];
                  this.vm.loadTrendingTracks();
                })
            }
            .width('100%')
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            .padding(16)
          } else {
            this.songList(this.vm.trendingTracks)
          }
        }
        .layoutWeight(1)
        .width('100%')
      }
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  songList(songs: Song[]) {
    List() {
      ForEach(songs, (song: Song) => {
        ListItem() {
          Column() {
            SongRow({
              song: song,
              onTap: () => {
                this.vm.dropSelectedSong = song;
              }
            })
            Divider()
              .strokeWidth(1)
              .color(BSColor.hairline)
              .padding({ left: 82 })
          }
        }
      }, (song: Song) => song.id)
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
  }

  // MARK: - Confirm

  @Builder
  confirmDrop(song: Song) {
    Scroll() {
      Column({ space: 24 }) {
        AsyncImage({ url: song.albumArtURL, side: 120, corner: 16 })

        Column({ space: 5 }) {
          Text(song.title.toUpperCase())
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(BSColor.textPrimary)
            .textAlign(TextAlign.Center)
          Text(song.artistName)
            .fontSize(BSText.subhead.size)
            .fontWeight(BSText.subhead.weight)
            .fontColor(BSColor.textSecondary)
        }
        .padding({ left: 24, right: 24 })

        Column({ space: 10 }) {
          Text($r('app.string.map_add_photo'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textSecondary)
            .width('100%')
            .textAlign(TextAlign.Start)

          if (this.vm.dropImagePreview !== null) {
            Stack({ alignContent: Alignment.TopEnd }) {
              Image(this.vm.dropImagePreview)
                .width('100%')
                .height(160)
                .objectFit(ImageFit.Cover)
                .borderRadius(12)
                .draggable(false)
              SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
                .fontSize(22)
                .fontColor([Color.White])
                .padding(8)
                .onClick(() => {
                  this.vm.clearDropImage();
                })
            }
            .width('100%')
          } else {
            Row({ space: 12 }) {
              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.camera'))
                  .fontSize(16)
                  .fontColor([BSColor.textPrimary])
                Text($r('app.string.map_camera'))
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(BSColor.textPrimary)
              }
              .layoutWeight(1)
              .height(46)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(BSColor.surface)
              .borderRadius(BSRadius.SM)
              .onClick(() => {
                this.addFromCamera();
              })

              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.picture'))
                  .fontSize(16)
                  .fontColor([BSColor.textPrimary])
                Text($r('app.string.map_library'))
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(BSColor.textPrimary)
              }
              .layoutWeight(1)
              .height(46)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(BSColor.surface)
              .borderRadius(BSRadius.SM)
              .onClick(() => {
                this.addFromLibrary();
              })
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding({ left: 24, right: 24 })

        Column({ space: 6 }) {
          Text($r('app.string.map_add_note'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textSecondary)
            .width('100%')
            .textAlign(TextAlign.Start)
          BopTextEditor({
            placeholder: $r('app.string.map_note_placeholder'),
            text: this.vm.dropNote,
            maxLength: NOTE_MAX,
            onTextChange: (value: string) => {
              this.vm.dropNote = value;
            }
          })
        }
        .width('100%')
        .padding({ left: 24, right: 24 })

        if (this.vm.errorMessage !== null) {
          Text(this.vm.errorMessage)
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.danger)
            .width('100%')
            .textAlign(TextAlign.Start)
            .padding({ left: 24, right: 24 })
        }

        Row({ space: 12 }) {
          BSSecondaryButton({
            label: $r('app.string.map_change_song'),
            onTap: () => {
              this.vm.deselectSong();
            }
          })
            .layoutWeight(1)
          BSPrimaryButton({
            label: $r('app.string.map_drop_it'),
            loading: this.vm.isDropping,
            onTap: () => {
              this.vm.dropSong();
            }
          })
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 24, right: 24 })
      }
      .width('100%')
      .padding({ top: 20, bottom: 20 })
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  @Builder
  centred() {
    Column() {
      LoadingProgress()
        .width(32)
        .height(32)
        .color(BSColor.accent)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }
}
