import { Logger } from '../util/Logger';
import { User } from '../../model/User';

/**
 * Replaces NotificationCenter from the iOS build. Same event set, same
 * producers/consumers — only the transport differs.
 */
export enum AppEvent {
  /** 401 / disabled account: the session is gone, drop back to auth. */
  DidUnauthorize = 'didUnauthorize',
  UserDidBlock = 'userDidBlock',
  UserDidUnblock = 'userDidUnblock',
  /** Friend list changed anywhere (accept, remove). */
  FriendsDidChange = 'friendsDidChange',
  /** Current user's profile was saved; payload carries the updated User. */
  CurrentUserDidUpdate = 'currentUserDidUpdate',
  /** A message arrived (inbox socket or foreground push). */
  InboxDidChange = 'inboxDidChange',
  /** Friend-request push arrived in the foreground. */
  FriendRequestDidArrive = 'friendRequestDidArrive'
}

/** Payload union — one shape per event, all optional so emitters stay terse. */
export interface EventPayload {
  userId?: string;
  user?: User;
  conversationId?: string;
}

type Handler = (payload: EventPayload) => void;

export class EventBus {
  private static handlers: Map<string, Map<number, Handler>> = new Map<string, Map<number, Handler>>();
  private static nextId: number = 1;

  /** Returns a token to pass to `off` — ViewModels unsubscribe on dispose. */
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
    // Copy first: a handler may unsubscribe itself while we iterate.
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

/**
 * Collects a ViewModel's subscriptions so they can all be dropped at dispose —
 * the replacement for cancelling the iOS build's observer Tasks.
 */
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
