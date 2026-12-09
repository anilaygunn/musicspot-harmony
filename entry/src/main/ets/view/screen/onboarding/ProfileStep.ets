import { image } from '@kit.ImageKit';
import { Di } from '../../../di/Container';
import { OnboardingViewModel } from '../../../viewmodel/OnboardingViewModel';
import { BopTextEditor, BopTextField } from '../../component/BopTextField';
import { BSColor, BSText } from '../../theme/Theme';
import { StepFooter } from './StepFooter';

const AVATAR_SIZE: number = 100;
const BIO_MAX: number = 300;

@ComponentV2
export struct ProfileStep {
  @Require @Param vm: OnboardingViewModel;

  private async pickPhoto(): Promise<void> {
    const picked: image.PixelMap | null = await Di.get().photos.pickImage();
    if (picked !== null) {
      await this.vm.setPhoto(picked);
    }
  }

  build() {
    Column() {
      Scroll() {
        Column() {
          Column({ space: 8 }) {
            Text($r('app.string.ob_profile_title'))
              .fontSize(BSText.title2.size)
              .fontWeight(BSText.title2.weight)
              .fontFamily(BSText.title2.family)
              .fontColor(BSColor.textPrimary)
            Text($r('app.string.ob_profile_subtitle'))
              .fontSize(BSText.subhead.size)
              .fontWeight(BSText.subhead.weight)
              .fontColor(BSColor.textSecondary)
          }
          .margin({ top: 48, bottom: 36 })

          // Avatar picker — the + badge is the only accent-filled dot here.
          Stack({ alignContent: Alignment.BottomEnd }) {
            Stack() {
              if (this.vm.avatarPreview !== null) {
                Image(this.vm.avatarPreview)
                  .width('100%')
                  .height('100%')
                  .objectFit(ImageFit.Cover)
                  .draggable(false)
              } else {
                SymbolGlyph($r('sys.symbol.camera_fill'))
                  .fontSize(28)
                  .fontColor([BSColor.textTertiary])
              }
            }
            .width(AVATAR_SIZE)
            .height(AVATAR_SIZE)
            .backgroundColor(BSColor.surface)
            .borderRadius(AVATAR_SIZE / 2)
            .clip(true)

            Stack() {
              SymbolGlyph($r('sys.symbol.plus'))
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor([BSColor.textInverse])
            }
            .width(26)
            .height(26)
            .backgroundColor(BSColor.accent)
            .borderRadius(13)
            .offset({ x: 2, y: 2 })
          }
          .onClick(() => {
            this.pickPhoto();
          })

          Column() {
            BopTextField({
              placeholder: $r('app.string.ob_display_name'),
              text: this.vm.displayName,
              verticalPadding: 16,
              onTextChange: (value: string) => {
                this.vm.setDisplayName(value);
              }
            })

            BopTextField({
              placeholder: $r('app.string.ob_username_placeholder'),
              text: this.vm.username,
              verticalPadding: 16,
              onTextChange: (value: string) => {
                this.vm.username = value;
                // Lowercases, strips what the handle may not contain, and
                // starts the availability probe.
                this.vm.sanitizeUsername();
              }
            })

            // Format hint, only while the handle is actually wrong.
            if (this.vm.username.length > 0 && !this.vm.usernameIsValid) {
              Text($r('app.string.ob_username_rule'))
                .fontSize(BSText.caption.size)
                .fontWeight(BSText.caption.weight)
                .fontColor(BSColor.warning)
                .width('100%')
                .textAlign(TextAlign.Start)
                .margin({ top: 8 })
            }

            BopTextEditor({
              placeholder: $r('app.string.ob_bio_optional'),
              text: this.vm.bio,
              maxLength: BIO_MAX,
              minHeight: 72,
              counterInline: true,
              onTextChange: (value: string) => {
                this.vm.setBio(value);
              }
            })
          }
          .width('100%')
          .padding({ left: 24, right: 24 })
          .margin({ top: 40 })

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
        showBack: false,
        nextLabel: $r('app.string.common_next'),
        nextEnabled: this.vm.step1IsValid,
        onNext: () => {
          this.vm.goToStep(2);
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
