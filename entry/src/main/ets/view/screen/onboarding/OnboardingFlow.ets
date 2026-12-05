import { Di } from '../../../di/Container';
import { AppState } from '../../../viewmodel/AppState';
import { OnboardingViewModel } from '../../../viewmodel/OnboardingViewModel';
import { BSColor } from '../../theme/Theme';
import { ArtistsStep } from './ArtistsStep';
import { ProfileStep } from './ProfileStep';
import { SummaryStep } from './SummaryStep';
import { TracksStep } from './TracksStep';

const TOTAL_STEPS: number = 4;
const FADE: TransitionEffect = TransitionEffect.OPACITY.animation({
  duration: 350,
  curve: Curve.EaseInOut
});

/**
 * The four-step profile setup.
 *
 * Steps move only through the footer buttons. A swipeable pager let users skip
 * past step 1 without a username, so there is deliberately no swipe here — and
 * goToStep refuses to leave step 1 while the profile is incomplete.
 */
@ComponentV2
export struct OnboardingFlow {
  @Require @Param appState: AppState;
  @Local vm: OnboardingViewModel = Di.get().newOnboardingViewModel();

  build() {
    Column() {
      // Progress hairline — the filled part is the only moving thing up here.
      Stack({ alignContent: Alignment.Start }) {
        Row()
          .width('100%')
          .height(2)
          .backgroundColor(BSColor.hairline)
        Row()
          .width(`${(this.vm.currentStep / TOTAL_STEPS) * 100}%`)
          .height(2)
          .backgroundColor(BSColor.accent)
          .animation({ duration: 350, curve: Curve.EaseInOut })
      }
      .width('100%')
      .height(2)

      Stack() {
        if (this.vm.currentStep === 1) {
          ProfileStep({ vm: this.vm })
            .transition(FADE)
        } else if (this.vm.currentStep === 2) {
          ArtistsStep({ vm: this.vm })
            .transition(FADE)
        } else if (this.vm.currentStep === 3) {
          TracksStep({ vm: this.vm })
            .transition(FADE)
        } else {
          SummaryStep({ vm: this.vm, appState: this.appState })
            .transition(FADE)
        }
      }
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
