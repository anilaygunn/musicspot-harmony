import { Di } from '../../di/Container';
import { AppRoute, AppState } from '../../viewmodel/AppState';
import { AuthFlow } from '../screen/auth/AuthFlow';
import { MainTabShell } from '../screen/MainTab';
import { OnboardingFlow } from '../screen/onboarding/OnboardingFlow';
import { Splash } from '../screen/Splash';
import { BSColor, Fonts } from '../theme/Theme';

const FADE: TransitionEffect = TransitionEffect.OPACITY.animation({
  duration: 300,
  curve: Curve.EaseInOut
});

/**
 * The app's one page, and its router — the port of ContentView.swift.
 * AppState.currentRoute decides which screen is mounted; every transition is
 * the same cross-fade the iOS build used.
 */
@Entry
@ComponentV2
struct Index {
  @Local appState: AppState = Di.get().appState;

  aboutToAppear(): void {
    // Registers the display face and checks that it took; if it did not, every
    // style falls back to the system font instead of drawing boxes.
    Fonts.register(this.getUIContext());
  }

  build() {
    Stack() {
      if (this.appState.currentRoute === AppRoute.Splash) {
        Splash({ appState: this.appState })
          .transition(FADE)
      } else if (this.appState.currentRoute === AppRoute.Auth) {
        AuthFlow({ appState: this.appState })
          .transition(FADE)
      } else if (this.appState.currentRoute === AppRoute.Onboarding) {
        OnboardingFlow({ appState: this.appState })
          .transition(FADE)
      } else {
        MainTabShell({ appState: this.appState })
          .transition(FADE)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
