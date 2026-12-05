import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { Container, Di } from '../di/Container';
import { DevMode } from '../dev/DevMode';
import { NotificationRoute, NotificationService } from '../core/platform/NotificationService';
import { AppEnv } from '../core/util/AppEnv';
import { Logger } from '../core/util/Logger';

/**
 * The app's single UIAbility — the HarmonyOS counterpart of AppDelegate +
 * the SwiftUI App struct.
 *
 * Its one real job here is handing the ability context to AppEnv: storage,
 * resources and pickers all need it, and nothing in the core layer works
 * before it is set.
 */
export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    AppEnv.setContext(this.context);
    // Context first, container second: preferences open against the context.
    // DevMode.parts() is empty unless dev mode is on, so this is the real
    // container in a normal build.
    Di.install(new Container(DevMode.parts()));
    Logger.info('EntryAbility onCreate');
    EntryAbility.handleWant(want);
  }

  /** Cold start delivers it to onCreate, a warm one lands here. */
  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    EntryAbility.handleWant(want);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('view/pages/Index', (err) => {
      if (err.code) {
        Logger.error(`loadContent failed: ${JSON.stringify(err)}`);
        return;
      }
      Logger.info('content loaded');
    });
  }

  onWindowStageDestroy(): void {
    Logger.info('EntryAbility onWindowStageDestroy');
  }

  onDestroy(): void {
    Logger.info('EntryAbility onDestroy');
  }

  /**
   * Two things arrive this way, and both are parked on AppState for the main
   * shell to act on once it exists:
   *  - a tapped notification, whose payload is in want.parameters
   *  - a deep link (bopspot://drop/{id} or https://bopspot.app/drop/{id}),
   *    which arrives as want.uri
   * Test the link with `hdc shell aa start -U bopspot://drop/123`.
   */
  private static handleWant(want: Want): void {
    const route: NotificationRoute | null = NotificationService.routeFrom(want);
    if (route !== null) {
      Logger.info(`notification route: ${route.kind}`);
      Di.get().appState.pendingRoute = route;
    }
    const uri: string | undefined = want.uri;
    if (uri !== undefined && uri.length > 0) {
      Logger.info(`deep link: ${uri}`);
      Di.get().appState.handleDeepLink(uri);
    }
  }
}
