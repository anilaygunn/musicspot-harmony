import { Di } from '../../../di/Container';
import { AppState } from '../../../viewmodel/AppState';
import { AuthStep, AuthViewModel } from '../../../viewmodel/AuthViewModel';
import { BSColor } from '../../theme/Theme';
import { EmailStep } from './EmailStep';
import { OtpStep } from './OtpStep';

const OTP_ROUTE: string = 'otp';

/**
 * Email → OTP, the port of AuthView's NavigationStack.
 *
 * The ViewModel's `step` stays the single source of truth: @Monitor pushes and
 * pops the NavPathStack to match it, and the destination's back handler writes
 * `step` back, so a system back gesture and the on-screen chevron behave the
 * same way.
 */
@ComponentV2
export struct AuthFlow {
  @Require @Param appState: AppState;
  @Local vm: AuthViewModel = Di.get().newAuthViewModel();
  private stack: NavPathStack = new NavPathStack();

  /** Pushes only; the pop belongs to whoever went back (see OtpStep's onBack). */
  @Monitor('vm.step')
  onStepChange(): void {
    if (this.vm.step === AuthStep.OtpInput && this.stack.size() === 0) {
      this.stack.pushPathByName(OTP_ROUTE, null);
    }
  }

  aboutToDisappear(): void {
    // The resend countdown must not outlive the screen.
    this.vm.dispose();
  }

  @Builder
  destination(name: string) {
    NavDestination() {
      if (name === OTP_ROUTE) {
        OtpStep({
          vm: this.vm,
          appState: this.appState,
          onBack: () => {
            this.stack.pop();
            this.vm.step = AuthStep.EmailInput;
          }
        })
      }
    }
    .hideTitleBar(true)
    .backgroundColor(BSColor.bgPrimary)
    .onBackPressed((): boolean => {
      this.vm.step = AuthStep.EmailInput;
      // false: let the stack perform its own pop.
      return false;
    })
  }

  build() {
    Navigation(this.stack) {
      EmailStep({ vm: this.vm })
    }
    .hideTitleBar(true)
    .mode(NavigationMode.Stack)
    .navDestination(this.destination)
    .backgroundColor(BSColor.bgPrimary)
  }
}
