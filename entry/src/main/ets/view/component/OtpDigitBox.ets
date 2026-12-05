import { BSColor, BSMetric, BSRadius } from '../theme/Theme';

/**
 * One digit cell. `surface` rather than `surfaceElevated`: elevated is pure
 * white in light mode, which made the empty boxes vanish against the page.
 */
@ComponentV2
export struct OtpDigitBox {
  @Param digit: string = '';
  @Param active: boolean = false;

  build() {
    Stack() {
      if (this.digit.length > 0) {
        Text(this.digit)
          .fontSize(22)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
      }
    }
    .width(BSMetric.OTP_BOX_WIDTH)
    .height(BSMetric.OTP_BOX_HEIGHT)
    .backgroundColor(BSColor.surface)
    .borderRadius(BSRadius.SM)
    .borderWidth(this.active ? 2 : 0)
    .borderColor(this.active ? BSColor.accent : Color.Transparent)
    .animation({ duration: 200, curve: Curve.EaseOut })
  }
}
