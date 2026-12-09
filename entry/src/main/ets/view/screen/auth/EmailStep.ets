import { AuthViewModel } from '../../../viewmodel/AuthViewModel';
import { BSPrimaryButton } from '../../component/BSButton';
import { BSColor, BSMetric, BSRadius, BSText } from '../../theme/Theme';

@ComponentV2
export struct EmailStep {
  @Require @Param vm: AuthViewModel;
  @Local focused: boolean = false;

  build() {
    Column() {
      Blank()

      Image($r('app.media.logo_musicspot'))
        .width(100)
        .height(100)
        .objectFit(ImageFit.Contain)
        .draggable(false)
        .margin({ bottom: 28 })

      Text($r('app.string.auth_title'))
        .fontSize(BSText.title1.size)
        .fontWeight(BSText.title1.weight)
        .fontFamily(BSText.title1.family)
        .fontColor(BSColor.textPrimary)
        .margin({ bottom: 10 })

      Text($r('app.string.auth_subtitle'))
        .fontSize(BSText.subhead.size)
        .fontWeight(BSText.subhead.weight)
        .fontColor(BSColor.textSecondary)
        .textAlign(TextAlign.Center)
        .padding({ left: 40, right: 40 })
        .margin({ bottom: 40 })

      // The focus ring is the only accent on this screen.
      TextInput({ text: this.vm.email, placeholder: $r('app.string.auth_email_placeholder') })
        .type(InputType.Email)
        .fontSize(BSText.body.size)
        .fontWeight(BSText.body.weight)
        .fontColor(BSColor.textPrimary)
        .placeholderColor(BSColor.textTertiary)
        .height(BSMetric.FIELD_HEIGHT)
        .backgroundColor(BSColor.surface)
        .borderRadius(BSRadius.SM)
        .borderWidth(this.focused ? 2 : 0)
        .borderColor(this.focused ? BSColor.accent : Color.Transparent)
        .animation({ duration: 200, curve: Curve.EaseOut })
        .margin({ left: 24, right: 24, bottom: 8 })
        .onFocus(() => {
          this.focused = true;
        })
        .onBlur(() => {
          this.focused = false;
        })
        .onChange((value: string) => {
          this.vm.email = value;
        })
        .onSubmit(() => {
          this.vm.continueWithEmail();
        })

      if (this.vm.errorMessage !== null) {
        Text(this.vm.errorMessage)
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.danger)
          .padding({ left: 24, right: 24 })
          .margin({ bottom: 8 })
      }

      BSPrimaryButton({
        label: $r('app.string.auth_continue_email'),
        loading: this.vm.isLoading,
        onTap: () => {
          this.vm.continueWithEmail();
        }
      })
        .margin({ left: 24, right: 24, top: 8 })

      Blank()

      // ponytail: the two links become sheets in the legal slice — the
      // documents themselves are not ported yet.
      Column({ space: 4 }) {
        Text($r('app.string.auth_legal_prefix'))
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.textTertiary)
        Row() {
          Text($r('app.string.auth_terms'))
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.textSecondary)
            .decoration({ type: TextDecorationType.Underline })
          Text($r('app.string.auth_and'))
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.textTertiary)
          Text($r('app.string.auth_privacy'))
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.textSecondary)
            .decoration({ type: TextDecorationType.Underline })
        }
      }
      .padding({ left: 40, right: 40, bottom: 24 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
