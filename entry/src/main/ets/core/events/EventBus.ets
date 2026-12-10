import { Logger } from '../util/Logger';
import { User } from '../../model/User';

export enum AppEvent {
  DidUnauthorize = 'didUnauthorize',
  UserDidBlock = 'userDidBlock',
  UserDidUnblock = 'userDidUnblock',
  FriendsDidChange = 'friendsDidChange',
  CurrentUserDidUpdate = 'currentUserDidUpdate',
  InboxDidChange = 'inboxDidChange',
  FriendRequestDidArrive = 'friendRequestDidArrive'
}

export interface EventPayload {
  userId?: string;
  user?: User;
  conversationId?: string;
}

type Handler = (payload: EventPayload) => void;

export class EventBus {
  private static handlers: Map<string, Map<number, Handler>> = new Map<string, Map<number, Handler>>();
  private static nextId: number = 1;

  static on(event: AppEvent, handler: Handler): number {
    const key: string = event as string;
    let bucket: Map<number, Handler> | undefined = EventBus.handlers.get(key);
    if (bucket === undefined) {
      bucket = new Map<number, Handler>();
      EventBus.handlers.set(key, bucket);
    }
    const id: number = EventBus.nextId++;
    bucket.set(id, handler);
    return id;
  }

  static off(event: AppEvent, token: number): void {
    const bucket: Map<number, Handler> | undefined = EventBus.handlers.get(event as string);
    if (bucket !== undefined) {
      bucket.delete(token);
    }
  }

  static emit(event: AppEvent, payload: EventPayload = {}): void {
    const bucket: Map<number, Handler> | undefined = EventBus.handlers.get(event as string);
    if (bucket === undefined) {
      return;
    }
    const snapshot: Handler[] = Array.from(bucket.values());
    for (const handler of snapshot) {
      try {
        handler(payload);
      } catch (err) {
        Logger.error(`EventBus handler for ${event} threw: ${err}`);
      }
    }
  }
}

interface Subscription {
  event: AppEvent;
  token: number;
}

export class EventSubscriptions {
  private items: Subscription[] = [];

  add(event: AppEvent, handler: (payload: EventPayload) => void): void {
    this.items.push({ event: event, token: EventBus.on(event, handler) });
  }

  clear(): void {
    for (const item of this.items) {
      EventBus.off(item.event, item.token);
    }
    this.items = [];
  }
}
