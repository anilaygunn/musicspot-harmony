import { Di } from '../../../di/Container';
import { AppState } from '../../../viewmodel/AppState';
import { AuthStep, AuthViewModel } from '../../../viewmodel/AuthViewModel';
import { BSColor } from '../../theme/Theme';
import { EmailStep } from './EmailStep';
import { OtpStep } from './OtpStep';

const OTP_ROUTE: string = 'otp';

@ComponentV2
export struct AuthFlow {
  @Require @Param appState: AppState;
  @Local vm: AuthViewModel = Di.get().newAuthViewModel();
  private stack: NavPathStack = new NavPathStack();

  @Monitor('vm.step')
  onStepChange(): void {
    if (this.vm.step === AuthStep.OtpInput && this.stack.size() === 0) {
      this.stack.pushPathByName(OTP_ROUTE, null);
    }
  }

  aboutToDisappear(): void {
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
