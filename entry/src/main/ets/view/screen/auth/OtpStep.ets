import { Strings } from '../../../core/util/Strings';
import { AppState } from '../../../viewmodel/AppState';
import { AuthViewModel } from '../../../viewmodel/AuthViewModel';
import { BSPrimaryButton } from '../../component/BSButton';
import { OtpDigitBox } from '../../component/OtpDigitBox';
import { BSColor, BSMetric, BSText } from '../../theme/Theme';

const OTP_LENGTH: number = 6;

@ComponentV2
export struct OtpStep {
  @Require @Param vm: AuthViewModel;
  @Require @Param appState: AppState;
  @Event onBack: () => void = () => {
  };

  private digitAt(index: number): string {
    const code: string = this.vm.otpCode;
    return index < code.length ? code.charAt(index) : '';
  }

  /** A numeric keyboard can still deliver separators on some layouts. */
  private static digitsOnly(value: string): string {
    let digits: string = '';
    for (const char of value) {
      if (char >= '0' && char <= '9') {
        digits += char;
      }
    }
    return digits.substring(0, OTP_LENGTH);
  }

  build() {
    Column({ space: 30 }) {
      Row() {
        Text('‹')
          .fontSize(34)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .width(40)
          .height(40)
          .textAlign(TextAlign.Center)
          .onClick(() => this.onBack())
        Blank()
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 20 })

      Blank()

      Column({ space: 12 }) {
        Text($r('app.string.otp_title'))
          .fontSize(BSText.title1.size)
          .fontWeight(BSText.title1.weight)
          .fontFamily(BSText.title1.family)
          .fontColor(BSColor.textPrimary)
        Text($r('app.string.otp_sent_to'))
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontColor(BSColor.textSecondary)
        Text(this.vm.email)
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
      }
      .padding({ left: 24, right: 24 })

      // The boxes are decoration; a transparent TextInput lies on top of them
      // so a tap anywhere raises the keyboard and the text lands in one place.
      Stack() {
        Row({ space: 12 }) {
          ForEach([0, 1, 2, 3, 4, 5], (index: number) => {
            OtpDigitBox({
              digit: this.digitAt(index),
              active: this.vm.otpCode.length === index
            })
          }, (index: number) => index.toString())
        }

        TextInput({ text: this.vm.otpCode })
          .type(InputType.Number)
          .maxLength(OTP_LENGTH)
          .fontColor(Color.Transparent)
          .caretColor(Color.Transparent)
          .backgroundColor(Color.Transparent)
          .borderRadius(0)
          .height(BSMetric.OTP_BOX_HEIGHT)
          .onChange((value: string) => {
            this.vm.otpCode = OtpStep.digitsOnly(value);
          })
      }
      .padding({ top: 20, bottom: 20 })

      if (this.vm.errorMessage !== null) {
        Text(this.vm.errorMessage)
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.danger)
          .textAlign(TextAlign.Center)
          .padding({ left: 24, right: 24 })
      }

      Row({ space: 4 }) {
        Text($r('app.string.otp_no_code'))
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontColor(BSColor.textSecondary)
        if (this.vm.resendCooldown > 0) {
          Text(Strings.format($r('app.string.otp_resend_in'), this.vm.resendCooldown))
            .fontSize(BSText.subhead.size)
            .fontWeight(BSText.subhead.weight)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textSecondary)
        } else {
          Text($r('app.string.otp_resend'))
            .fontSize(BSText.subhead.size)
            .fontWeight(BSText.subhead.weight)
            .fontWeight(FontWeight.Bold)
            .fontColor(BSColor.accent)
            .onClick(() => {
              this.vm.resendCode();
            })
        }
      }

      BSPrimaryButton({
        label: $r('app.string.otp_verify'),
        loading: this.vm.isLoading,
        isEnabled: this.vm.otpCode.length === OTP_LENGTH,
        onTap: () => {
          this.vm.verifyOtp(this.appState);
        }
      })
        .margin({ left: 24, right: 24 })

      Blank()
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
