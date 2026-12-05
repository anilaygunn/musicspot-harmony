import { BSPrimaryButton } from '../../component/BSButton';
import { BSColor, BSText } from '../../theme/Theme';

/**
 * Shown once, before the first check-in. Location is only shared while
 * checked in, and the user has to say so explicitly.
 */
@ComponentV2
export struct CheckInConsentSheet {
  @Event onConfirm: () => void = () => {
  };
  @Event onCancel: () => void = () => {
  };

  build() {
    Column({ space: 24 }) {
      Column({ space: 10 }) {
        // The beacon glows in the presence colour — that is the promise.
        SymbolGlyph($r('sys.symbol.dot_radiowaves_left_and_right'))
          .fontSize(36)
          .fontColor([BSColor.live])
        Text($r('app.string.map_share_location_q'))
          .fontSize(BSText.title2.size)
          .fontWeight(BSText.title2.weight)
          .fontFamily(BSText.title2.family)
          .fontColor(BSColor.textPrimary)
          .textAlign(TextAlign.Center)
        Text($r('app.string.map_checkin_consent_body'))
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontColor(BSColor.textSecondary)
          .textAlign(TextAlign.Center)
          .padding({ left: 8, right: 8 })
      }

      Column({ space: 10 }) {
        BSPrimaryButton({
          label: $r('app.string.map_check_in'),
          onTap: () => this.onConfirm()
        })
        Text($r('app.string.map_not_now'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textSecondary)
          .textAlign(TextAlign.Center)
          .width('100%')
          .height(50)
          .onClick(() => this.onCancel())
      }
      .width('100%')
    }
    .width('100%')
    .padding(28)
    .backgroundColor(BSColor.bgPrimary)
  }
}
