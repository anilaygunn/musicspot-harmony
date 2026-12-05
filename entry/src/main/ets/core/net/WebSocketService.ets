import { webSocket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { WsEndpoints } from './Endpoints';
import { ISecureStore, SecureKeys } from '../storage/SecureStore';
import { AppEvent, EventBus } from '../events/EventBus';
import { Logger } from '../util/Logger';
import { MapUser, Drop } from '../../model/Drop';
import { Message } from '../../model/Message';
import { SocketFrame, SocketMessageFrame } from '../../model/Dto';

/**
 * Outgoing frame shapes. ArkTS has no untyped object literals, so every frame
 * the app sends is declared here; the field names are the wire names.
 */
interface PingFrame {
  type: string;
}

interface LocationUpdateFrame {
  type: string;
  lat: number;
  lng: number;
}

interface DropShareMetadata {
  drop_id: string;
  track_name: string;
  artist_name: string;
  album_art_url: string;
}

interface SendMessageFrame {
  type: string;
  conversation_id: string;
  body: string;
  msg_type?: string;
  metadata?: DropShareMetadata;
}

interface MarkReadFrame {
  type: string;
  conversation_id: string;
}

const PING: PingFrame = { type: 'ping' };

const MAX_BACKOFF_MS: number = 60_000;
const MAP_HEARTBEAT_MS: number = 10_000;
const CHAT_HEARTBEAT_MS: number = 30_000;

/**
 * One socket with reconnect + heartbeat. The iOS build repeated this logic
 * three times (map / chat / inbox); here it is written once and instantiated
 * three times, with the same backoff curve (1s doubling to 60s).
 */
class ManagedSocket {
  private name: string;
  private urlProvider: () => string | null;
  private onFrame: (text: string) => void;
  private heartbeatMs: number;
  private onHeartbeat: () => void;

  private socket: webSocket.WebSocket | null = null;
  private connected: boolean = false;
  private backoffMs: number = 1000;
  private heartbeatTimer: number = -1;
  private reconnectTimer: number = -1;
  /** Bumped on every (dis)connect so stale callbacks can be ignored. */
  private generation: number = 0;

  constructor(name: string, urlProvider: () => string | null, onFrame: (text: string) => void,
              heartbeatMs: number, onHeartbeat: () => void) {
    this.name = name;
    this.urlProvider = urlProvider;
    this.onFrame = onFrame;
    this.heartbeatMs = heartbeatMs;
    this.onHeartbeat = onHeartbeat;
  }

  get isConnected(): boolean {
    return this.connected;
  }

  connect(): void {
    if (this.connected) {
      return;
    }
    const url: string | null = this.urlProvider();
    if (url === null) {
      return;
    }

    this.generation++;
    const generation: number = this.generation;
    const socket: webSocket.WebSocket = webSocket.createWebSocket();
    this.socket = socket;

    socket.on('message', (err: BusinessError, value: string | ArrayBuffer) => {
      if (generation !== this.generation) {
        return;
      }
      if (err) {
        Logger.warn(`${this.name} socket message error: ${err.message}`);
        return;
      }
      if (typeof value === 'string') {
        this.onFrame(value as string);
      }
    });

    socket.on('close', () => {
      if (generation !== this.generation) {
        return;
      }
      this.connected = false;
      this.scheduleReconnect();
    });

    socket.on('error', (err: BusinessError) => {
      if (generation !== this.generation) {
        return;
      }
      Logger.warn(`${this.name} socket error: ${err.message}`);
      this.connected = false;
      this.scheduleReconnect();
    });

    socket.connect(url, (err: BusinessError, ok: boolean) => {
      if (generation !== this.generation) {
        return;
      }
      if (err || !ok) {
        this.connected = false;
        this.scheduleReconnect();
        return;
      }
      this.connected = true;
      this.backoffMs = 1000;
      this.startHeartbeat();
    });
  }

  disconnect(): void {
    this.generation++;
    this.stopTimers();
    const socket: webSocket.WebSocket | null = this.socket;
    this.socket = null;
    this.connected = false;
    if (socket !== null) {
      socket.close((err: BusinessError) => {
        if (err) {
          Logger.warn(`${this.name} socket close failed: ${err.message}`);
        }
      });
    }
  }

  send(payload: Object): void {
    if (!this.connected || this.socket === null) {
      return;
    }
    this.socket.send(JSON.stringify(payload), (err: BusinessError) => {
      if (err) {
        Logger.warn(`${this.name} socket send failed: ${err.message}`);
      }
    });
  }

  private startHeartbeat(): void {
    this.stopHeartbeat();
    this.heartbeatTimer = setInterval(() => {
      this.onHeartbeat();
    }, this.heartbeatMs);
  }

  private stopHeartbeat(): void {
    if (this.heartbeatTimer !== -1) {
      clearInterval(this.heartbeatTimer);
      this.heartbeatTimer = -1;
    }
  }

  private stopTimers(): void {
    this.stopHeartbeat();
    if (this.reconnectTimer !== -1) {
      clearTimeout(this.reconnectTimer);
      this.reconnectTimer = -1;
    }
  }

  private scheduleReconnect(): void {
    this.stopTimers();
    const delay: number = this.backoffMs;
    this.backoffMs = Math.min(this.backoffMs * 2, MAX_BACKOFF_MS);
    this.reconnectTimer = setTimeout(() => {
      this.reconnectTimer = -1;
      this.connect();
    }, delay);
  }
}

export interface IWebSocketService {
  connectToMap(): void;

  disconnectMap(): void;

  sendLocationUpdate(latitude: number, longitude: number): void;

  connectToChat(conversationId: string): void;

  disconnectChat(): void;

  sendChatMessage(body: string): void;

  sendMarkRead(): void;

  sendDropShare(drop: Drop): void;

  connectToInbox(): void;

  disconnectInbox(): void;

  isLocationSharingEnabled: boolean;
  onNearbyUsers?: (users: MapUser[]) => void;
  onNewDrop?: (drop: Drop) => void;
  onNewChatMessage?: (message: Message) => void;
  onChatError?: (message: string) => void;
}

/**
 * Port of WebSocketManager.swift: the map socket, the per-conversation chat
 * socket and the global inbox socket.
 *
 * Platform note: @ohos.net.webSocket exposes no ping frame, so keep-alive is a
 * `{"type":"ping"}` text frame. The backend already ignores unknown frame
 * types (the iOS client relied on that for forward compatibility).
 */
export class WebSocketService implements IWebSocketService {
  private secure: ISecureStore;

  private mapSocket: ManagedSocket;
  private chatSocket: ManagedSocket;
  private inboxSocket: ManagedSocket;

  private currentConversationId: string | null = null;
  private pendingLatitude: number = 0;
  private pendingLongitude: number = 0;

  /**
   * Gate for sending location to the server. True only while the user is
   * actively checked in (App Store guideline 5.1.2 on iOS; same promise here).
   */
  isLocationSharingEnabled: boolean = false;

  onNearbyUsers?: (users: MapUser[]) => void;
  onNewDrop?: (drop: Drop) => void;
  onNewChatMessage?: (message: Message) => void;
  onChatError?: (message: string) => void;

  constructor(secure: ISecureStore) {
    this.secure = secure;

    this.mapSocket = new ManagedSocket('map',
      () => {
        const token: string | null = this.token();
        return token === null ? null : WsEndpoints.map(token);
      },
      (text: string) => this.handleMapFrame(text),
      MAP_HEARTBEAT_MS,
      () => this.mapHeartbeat());

    this.chatSocket = new ManagedSocket('chat',
      () => {
        const token: string | null = this.token();
        const conversationId: string | null = this.currentConversationId;
        if (token === null || conversationId === null) {
          return null;
        }
        return WsEndpoints.chat(conversationId, token);
      },
      (text: string) => this.handleChatFrame(text),
      CHAT_HEARTBEAT_MS,
      () => this.chatSocket.send(PING));

    this.inboxSocket = new ManagedSocket('inbox',
      () => {
        const token: string | null = this.token();
        return token === null ? null : WsEndpoints.inbox(token);
      },
      (text: string) => this.handleInboxFrame(text),
      CHAT_HEARTBEAT_MS,
      () => this.inboxSocket.send(PING));

    EventBus.on(AppEvent.DidUnauthorize, () => {
      this.disconnectMap();
      this.disconnectChat();
      this.disconnectInbox();
    });
  }

  // MARK: - Map

  connectToMap(): void {
    this.mapSocket.connect();
  }

  disconnectMap(): void {
    this.mapSocket.disconnect();
  }

  /** {"type":"location_update","lat":…,"lng":…} — only while checked in. */
  sendLocationUpdate(latitude: number, longitude: number): void {
    this.pendingLatitude = latitude;
    this.pendingLongitude = longitude;
    if (!this.isLocationSharingEnabled) {
      return;
    }
    const frame: LocationUpdateFrame = { type: 'location_update', lat: latitude, lng: longitude };
    this.mapSocket.send(frame);
  }

  private mapHeartbeat(): void {
    if (this.isLocationSharingEnabled && (this.pendingLatitude !== 0 || this.pendingLongitude !== 0)) {
      this.sendLocationUpdate(this.pendingLatitude, this.pendingLongitude);
    } else {
      this.mapSocket.send(PING);
    }
  }

  private handleMapFrame(text: string): void {
    const frame: SocketFrame | null = WebSocketService.parse(text);
    if (frame === null) {
      return;
    }
    if (frame.type === 'users_update' && frame.users !== undefined) {
      this.onNearbyUsers?.(MapUser.fromDtoList(frame.users));
      return;
    }
    if (frame.type === 'new_drop' && frame.drop !== undefined) {
      this.onNewDrop?.(Drop.fromDto(frame.drop));
    }
  }

  // MARK: - Chat

  connectToChat(conversationId: string): void {
    if (this.currentConversationId === conversationId && this.chatSocket.isConnected) {
      return;
    }
    // Keep onNewChatMessage wired across reconnects — only the socket is reset.
    this.chatSocket.disconnect();
    this.currentConversationId = conversationId;
    this.chatSocket.connect();
  }

  /** Call when leaving the chat screen; also clears the callbacks. */
  disconnectChat(): void {
    this.chatSocket.disconnect();
    this.currentConversationId = null;
    this.onNewChatMessage = undefined;
    this.onChatError = undefined;
  }

  sendChatMessage(body: string): void {
    const conversationId: string | null = this.currentConversationId;
    if (conversationId === null) {
      return;
    }
    const frame: SendMessageFrame = {
      type: 'send_message',
      conversation_id: conversationId,
      body: body
    };
    this.chatSocket.send(frame);
  }

  sendMarkRead(): void {
    const conversationId: string | null = this.currentConversationId;
    if (conversationId === null) {
      return;
    }
    const frame: MarkReadFrame = { type: 'mark_read', conversation_id: conversationId };
    this.chatSocket.send(frame);
  }

  sendDropShare(drop: Drop): void {
    const conversationId: string | null = this.currentConversationId;
    if (conversationId === null) {
      return;
    }
    const metadata: DropShareMetadata = {
      drop_id: drop.id,
      track_name: drop.trackName,
      artist_name: drop.artistName,
      album_art_url: drop.albumArtUrl ?? ''
    };
    const frame: SendMessageFrame = {
      type: 'send_message',
      conversation_id: conversationId,
      body: '',
      msg_type: 'drop_share',
      metadata: metadata
    };
    this.chatSocket.send(frame);
  }

  private handleChatFrame(text: string): void {
    const typed: SocketMessageFrame | null = WebSocketService.parseMessage(text);
    if (typed !== null && typed.type === 'new_message' && typed.message !== undefined) {
      this.onNewChatMessage?.(Message.fromDto(typed.message));
      return;
    }
    const frame: SocketFrame | null = WebSocketService.parse(text);
    if (frame !== null && frame.type === 'error' && frame.code === 'OBJECTIONABLE_CONTENT') {
      this.onChatError?.(frame.message ?? '');
    }
  }

  // MARK: - Inbox

  connectToInbox(): void {
    this.inboxSocket.connect();
  }

  disconnectInbox(): void {
    this.inboxSocket.disconnect();
  }

  private handleInboxFrame(text: string): void {
    const frame: SocketMessageFrame | null = WebSocketService.parseMessage(text);
    if (frame !== null && frame.type === 'new_message') {
      EventBus.emit(AppEvent.InboxDidChange);
    }
  }

  // MARK: - Helpers

  private token(): string | null {
    const token: string | null = this.secure.readString(SecureKeys.AUTH_TOKEN);
    return token !== null && token.length > 0 ? token : null;
  }

  private static parse(text: string): SocketFrame | null {
    try {
      return JSON.parse(text) as SocketFrame;
    } catch (err) {
      Logger.warn(`socket frame parse failed: ${err}`);
      return null;
    }
  }

  private static parseMessage(text: string): SocketMessageFrame | null {
    try {
      return JSON.parse(text) as SocketMessageFrame;
    } catch (err) {
      return null;
    }
  }
}
