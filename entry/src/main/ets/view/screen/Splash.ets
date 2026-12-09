import { delay } from '../../core/util/Debouncer';
import { AppState } from '../../viewmodel/AppState';
import { BSColor, BSText } from '../theme/Theme';

/** Minimum time the splash stays up, even if the session check is instant. */
const MINIMUM_MS: number = 1800;

@ComponentV2
export struct Splash {
  @Require @Param appState: AppState;
  private hasChecked: boolean = false;

  aboutToAppear(): void {
    if (this.hasChecked) {
      return;
    }
    this.hasChecked = true;
    this.start();
  }

  /** Both run together, so a fast check does not flash the screen. */
  private async start(): Promise<void> {
    const check: Promise<void> = this.appState.checkAuthState();
    const minimum: Promise<void> = delay(MINIMUM_MS);
    await check;
    await minimum;
  }

  build() {
    Stack() {
      // Ambient rings — the app's heartbeat.
      Circle()
        .width(400)
        .height(400)
        .fill(Color.Transparent)
        .stroke(BSColor.accent)
        .strokeWidth(2)
        .opacity(0.08)
      Circle()
        .width(620)
        .height(620)
        .fill(Color.Transparent)
        .stroke(BSColor.accent)
        .strokeWidth(2)
        .opacity(0.05)

      Column({ space: 40 }) {
        Image($r('app.media.logo_musicspot'))
          .width(200)
          .height(200)
          .objectFit(ImageFit.Contain)
          .borderRadius(35)
          .draggable(false)

        Column({ space: 15 }) {
          Text('Bop·Spot')
            .fontSize(BSText.display.size)
            .fontWeight(BSText.display.weight)
            .fontFamily(BSText.display.family)
            .fontColor(BSColor.textPrimary)

          Row({ space: 10 }) {
            Circle()
              .width(8)
              .height(8)
              .fill(BSColor.live)
            Text($r('app.string.splash_tagline'))
              .fontSize(BSText.micro.size)
              .fontWeight(BSText.micro.weight)
              .fontColor(BSColor.textSecondary)
              .letterSpacing(1.2)
          }
        }
      }
      .offset({ y: -20 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }
}
