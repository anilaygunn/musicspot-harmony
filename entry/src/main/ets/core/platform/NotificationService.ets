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
  activeConversationId: string | null;

  requestPermission(): Promise<void>;

  registerToken(): Promise<string | null>;

  clearBadge(): void;
}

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
      Logger.info(`notifications not enabled: ${err}`);
    }
  }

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
