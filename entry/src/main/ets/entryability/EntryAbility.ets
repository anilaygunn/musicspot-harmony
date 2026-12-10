import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { Container, Di } from '../di/Container';
import { NotificationRoute, NotificationService } from '../core/platform/NotificationService';
import { AppEnv } from '../core/util/AppEnv';
import { Logger } from '../core/util/Logger';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    AppEnv.setContext(this.context);
    Di.install(new Container());
    Logger.info('EntryAbility onCreate');
    EntryAbility.handleWant(want);
  }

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
