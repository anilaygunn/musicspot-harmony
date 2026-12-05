import { image } from '@kit.ImageKit';
import { Di } from '../../../di/Container';
import { UsernameRule } from '../../../model/User';
import { ProfileViewModel } from '../../../viewmodel/ProfileViewModel';
import { AsyncImage } from '../../component/AsyncImage';
import { BopTextEditor, BopTextField } from '../../component/BopTextField';
import { BSColor, BSText } from '../../theme/Theme';
import { PhotoEditorScreen } from '../photo/PhotoEditorScreen';

const AVATAR_SIZE: number = 90;
const BIO_MAX: number = 150;

@ComponentV2
export struct EditProfileSheet {
  @Require @Param vm: ProfileViewModel;
  @Event onClose: () => void = () => {
  };

  /** While set, the editor takes over this sheet — avatars crop square. */
  @Local pendingPhoto: image.PixelMap | null = null;

  private async pickPhoto(): Promise<void> {
    const picked: image.PixelMap | null = await Di.get().photos.pickImage();
    if (picked !== null) {
      this.pendingPhoto = picked;
    }
  }

  private async save(): Promise<void> {
    await this.vm.saveProfile();
    if (this.vm.errorMessage === null) {
      this.onClose();
    }
  }

  build() {
    if (this.pendingPhoto !== null) {
      PhotoEditorScreen({
        source: this.pendingPhoto,
        aspect: 1,
        onDone: (edited: image.PixelMap) => {
          this.pendingPhoto = null;
          this.vm.applyEditedPhoto(edited);
        },
        onCancel: () => {
          this.pendingPhoto = null;
        }
      })
    } else {
      this.form()
    }
  }

  @Builder
  form() {
    Column() {
      Row() {
        Text($r('app.string.common_cancel'))
          .fontSize(BSText.body.size)
          .fontColor(BSColor.accent)
          .onClick(() => this.onClose())
        Text($r('app.string.profile_edit'))
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        if (this.vm.isSavingProfile) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color(BSColor.accent)
        } else {
          Text($r('app.string.common_save'))
            .fontSize(BSText.body.size)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.accent)
            .onClick(() => {
              this.save();
            })
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 12 })

      Scroll() {
        Column({ space: 24 }) {
          // Photo with a camera scrim over it, as on iOS.
          Stack() {
            if (this.vm.editImagePreview !== null) {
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
            Stack() {
              SymbolGlyph($r('sys.symbol.camera'))
                .fontSize(22)
                .fontColor([Color.White])
            }
            .width(AVATAR_SIZE)
            .height(AVATAR_SIZE)
            .backgroundColor(BSColor.overlay)
            .borderRadius(AVATAR_SIZE / 2)
          }
          .onClick(() => {
            this.pickPhoto();
          })

          Column({ space: 20 }) {
            Column({ space: 6 }) {
              Text($r('app.string.ob_display_name'))
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
                .width('100%')
                .textAlign(TextAlign.Start)
              BopTextField({
                placeholder: $r('app.string.profile_your_name'),
                text: this.vm.editDisplayName,
                onTextChange: (value: string) => {
                  this.vm.editDisplayName = value;
                }
              })
            }

            Column({ space: 6 }) {
              Text($r('app.string.profile_username'))
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
                .width('100%')
                .textAlign(TextAlign.Start)
              BopTextField({
                placeholder: $r('app.string.profile_username_placeholder'),
                text: this.vm.editUsername,
                onTextChange: (value: string) => {
                  // Same charset rule as onboarding.
                  this.vm.editUsername = UsernameRule.sanitized(value);
                }
              })
            }

            Column({ space: 6 }) {
              Text($r('app.string.profile_bio'))
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.textSecondary)
                .width('100%')
                .textAlign(TextAlign.Start)
              BopTextEditor({
                placeholder: $r('app.string.profile_bio_placeholder'),
                text: this.vm.editBio,
                maxLength: BIO_MAX,
                onTextChange: (value: string) => {
                  this.vm.editBio = value;
                }
              })
            }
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
