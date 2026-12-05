import { common } from '@kit.AbilityKit';

/**
 * Holds the ability context so non-UI layers (storage, pickers, resources) can
 * reach it without threading a context parameter through every call.
 * Set once from EntryAbility.onCreate.
 */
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
