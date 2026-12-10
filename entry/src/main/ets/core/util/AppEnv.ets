import { common } from '@kit.AbilityKit';

export class AppEnv {
  private static ctx: common.UIAbilityContext | null = null;

  static setContext(context: common.UIAbilityContext): void {
    AppEnv.ctx = context;
  }

  static get context(): common.UIAbilityContext {
    if (AppEnv.ctx === null) {
      throw new Error('AppEnv.context used before EntryAbility.onCreate');
    }
    return AppEnv.ctx;
  }

  static get isReady(): boolean {
    return AppEnv.ctx !== null;
  }
}
