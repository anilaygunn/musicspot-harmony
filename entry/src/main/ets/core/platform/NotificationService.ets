import { Want } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { pushService } from '@kit.PushKit';
import { IKeyValueStore, StoreKeys } from '../storage/KeyValueStore';
import { AppEnv } from '../util/AppEnv';
import { Logger } from '../util/Logger';

export enum NotificationRouteKind {
  Messages,
  FriendRequests,
  Feed,
  Drop
}

/** ArkTS enums carry no payload, so the ids ride alongside the kind. */
export class NotificationRoute {
  kind: NotificationRouteKind;
  conversationId?: string;
  dropId?: string;

  constructor(kind: NotificationRouteKind, conversationId?: string, dropId?: string) {
    this.kind = kind;
    this.conversationId = conversationId;
    this.dropId = dropId;
  }
}

export interface INotificationService {
  /**
   * Set by the chat screen while a conversation is open, so a push for the
   * thread being read can be suppressed. On iOS the app could decide that as
   * the notification arrived; on HarmonyOS only a PushExtensionAbility sees a
   * data message, so this is the state that extension will consult.
   */
  activeConversationId: string | null;

  requestPermission(): Promise<void>;

  /** Fetches the push token and binds it to the account. */
  registerToken(): Promise<string | null>;

  clearBadge(): void;
}

/**
 * Push Kit's side of notifications: permission, the device token and the
 * badge. Turning a tapped notification into a route is `routeFrom`, because
 * HarmonyOS delivers the tap as a Want to the ability rather than a callback.
 */
export class NotificationService implements INotificationService {
  activeConversationId: string | null = null;

  private prefs: IKeyValueStore;

  constructor(prefs: IKeyValueStore) {
    this.prefs = prefs;
  }

  async requestPermission(): Promise<void> {
    try {
      if (await notificationManager.isNotificationEnabled()) {
        return;
      }
      await notificationManager.requestEnableNotification(AppEnv.context);
    } catch (err) {
      // Declined, or already answered: neither is worth surfacing.
      Logger.info(`notifications not enabled: ${err}`);
    }
  }

  /**
   * The token can change between launches, so it is fetched every time and
   * remembered — sign-out needs it to unbind this device from the account.
   */
  async registerToken(): Promise<string | null> {
    try {
      const token: string = await pushService.getToken();
      if (token.length === 0) {
        return null;
      }
      this.prefs.put(StoreKeys.LAST_DEVICE_TOKEN, token);
      return token;
    } catch (err) {
      Logger.warn(`push token unavailable: ${err}`);
      return null;
    }
  }

  clearBadge(): void {
    notificationManager.setBadgeNumber(0).catch((err: Object) => {
      Logger.warn(`badge not cleared: ${err}`);
    });
  }

  /**
   * Same payload keys the iOS build read. A notification tap launches or
   * resumes the ability, so the payload arrives in want.parameters.
   */
  static routeFrom(want: Want): NotificationRoute | null {
    const params: Record<string, Object> | undefined = want.parameters;
    if (params === undefined) {
      return null;
    }
    const type: string = NotificationService.text(params, 'type');
    if (type.length === 0) {
      return null;
    }
    if (type === 'new_message') {
      const conversationId: string = NotificationService.text(params, 'conversation_id');
      return new NotificationRoute(NotificationRouteKind.Messages,
        conversationId.length > 0 ? conversationId : undefined);
    }
    if (type === 'friend_request' || type === 'friend_request_accepted') {
      return new NotificationRoute(NotificationRouteKind.FriendRequests);
    }
    if (type === 'new_drop' || type === 'drop_liked' || type === 'drop_commented') {
      const dropId: string = NotificationService.text(params, 'drop_id');
      // Straight to the drop when the payload names one.
      return dropId.length > 0
        ? new NotificationRoute(NotificationRouteKind.Drop, undefined, dropId)
        : new NotificationRoute(NotificationRouteKind.Feed);
    }
    return null;
  }

  private static text(params: Record<string, Object>, key: string): string {
    const value: Object | undefined = params[key];
    return typeof value === 'string' ? value as string : '';
  }
}
