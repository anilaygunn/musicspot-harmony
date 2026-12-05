import { BSPrimaryButton, BSSecondaryButton } from '../../component/BSButton';
import { BSColor } from '../../theme/Theme';

/**
 * The pinned bar every onboarding step ends with. It sits outside the scroll
 * view on purpose: hints and error messages appear and disappear above it, and
 * the button must not move when they do.
 */
@ComponentV2
export struct StepFooter {
  @Param showBack: boolean = true;
  @Param nextLabel: ResourceStr = '';
  @Param nextEnabled: boolean = true;
  @Param nextLoading: boolean = false;
  @Event onBack: () => void = () => {
  };
  @Event onNext: () => void = () => {
  };

  build() {
    Row({ space: 12 }) {
      if (this.showBack) {
        BSSecondaryButton({
          label: $r('app.string.common_back'),
          leadingChevron: true,
          onTap: () => this.onBack()
        })
          .layoutWeight(1)
      }
      BSPrimaryButton({
        label: this.nextLabel,
        isEnabled: this.nextEnabled,
        loading: this.nextLoading,
        onTap: () => this.onNext()
      })
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 24, right: 24, top: 12, bottom: 12 })
    .backgroundColor(BSColor.bgPrimary)
  }
}
