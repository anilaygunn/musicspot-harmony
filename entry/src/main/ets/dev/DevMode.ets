import { http } from '@kit.NetworkKit';
import { ContainerParts } from '../di/Container';
import { FormPart, IHttpClient } from '../core/net/HttpClient';
import { IWebSocketService } from '../core/net/WebSocketService';
import { GeoPoint, ILocationService } from '../core/platform/LocationService';
import { Logger } from '../core/util/Logger';
import { Drop, MapUser } from '../model/Drop';
import { MapUserDto } from '../model/Dto';
import { Message } from '../model/Message';
import { DevSeed } from './DevSeed';

/**
 * Offline development mode.
 *
 * ENABLED swaps the HTTP client and the sockets for canned ones, so the app can
 * be walked end to end with no backend: sign in with any email and the OTP
 * below, and every screen comes up populated.
 *
 * It replaces only the two transport seams the container exposes, so every
 * repository, mapper and ViewModel still runs for real — this is the app, not a
 * mock of it.
 *
 * ────────────────────────────────────────────────────────────────────────────
 *  SET ENABLED BACK TO false BEFORE BUILDING ANYTHING YOU SHIP.
 *  While it is true the app never talks to api.bopspot.app at all.
 * ────────────────────────────────────────────────────────────────────────────
 */
export class DevMode {
  static readonly ENABLED: boolean = true;

  /** Any 6-digit code is accepted; this is the one to type. */
  static readonly OTP: string = '000000';

  static parts(): ContainerParts {
    if (!DevMode.ENABLED) {
      return {};
    }
    Logger.info('DEV MODE: canned transport, no network');
    return {
      http: new DevHttpClient(),
      sockets: new DevSockets(),
      locationService: new DevLocation()
    };
  }
}

function envelope(data: string): string {
  return `{"data":${data}}`;
}

function one(value: Object): string {
  return envelope(JSON.stringify(value));
}

function list(values: Object[]): string {
  return envelope(JSON.stringify(values));
}

/** Canned answers, matched on the path the repositories ask for. */
class DevHttpClient implements IHttpClient {
  async send(path: string, method: http.RequestMethod, jsonBody?: Object): Promise<string> {
    return DevHttpClient.answer(path, method);
  }

  async upload(path: string, method: http.RequestMethod, parts: FormPart[]): Promise<string> {
    // Onboarding and profile saves both answer with the signed-in user.
    if (path.includes('/api/drops/create')) {
      return one(DevSeed.myDrops[0]);
    }
    return one(DevSeed.me);
  }

  async sendWithBearer(path: string, method: http.RequestMethod, bearer: string,
                       jsonBody?: Object): Promise<void> {
  }

  private static answer(path: string, method: http.RequestMethod): string {
    // Auth — any email, any 6-digit code.
    if (path.includes('/api/auth/send-otp')) {
      Logger.info(`DEV MODE: OTP is ${DevMode.OTP}`);
      return envelope('{}');
    }
    if (path.includes('/api/auth/verify-otp')) {
      return envelope(`{"token":"dev-token","user":${JSON.stringify(DevSeed.me)},"is_new_user":false}`);
    }

    // Profile. /me carries the counts beside the user and embeds the drops.
    if (path.includes('/api/users/me')) {
      return envelope(`{"user":${JSON.stringify(DevSeed.me)},"drop_count":${DevSeed.myDrops.length},`
        + `"friend_count":${DevSeed.friends.length},`
        + `"drops":${JSON.stringify(DevSeed.embeddedDrops())}}`);
    }
    if (path.includes('/api/users/blocked')) {
      return list([]);
    }
    if (path.includes('/api/users/search')) {
      return list(DevSeed.friends.concat([DevSeed.ava, DevSeed.jonas]));
    }
    if (path.includes('/api/users/') && path.includes('/drops')) {
      return list(DevSeed.myDrops);
    }
    if (path.includes('/api/users/') && !path.includes('device-token')) {
      // Someone else's profile: the same shape, their own drops.
      return envelope(`{"user":${JSON.stringify(DevSeed.maya)},"drop_count":3,"friend_count":34,`
        + `"friend_status":"friends","is_blocked_by_me":false,`
        + `"drops":${JSON.stringify(DevSeed.embeddedDrops())}}`);
    }

    // Music
    if (path.includes('/api/music/search')) {
      return path.includes('type=artist') ? list(DevSeed.artists) : list(DevSeed.songs);
    }
    if (path.includes('/api/music/track/')) {
      return one(DevSeed.songs[0]);
    }

    // Drops and the feed
    if (path.includes('/api/feed')) {
      return `{"data":${JSON.stringify(DevSeed.feed)},"meta":{"has_more":false}}`;
    }
    if (path.includes('/api/drops/nearby')) {
      return list(DevSeed.nearby);
    }
    if (path.includes('/comments')) {
      return method === http.RequestMethod.POST
        ? one(DevSeed.comments[0])
        : list(DevSeed.comments);
    }
    if (path.includes('/api/drops/')) {
      return one(DevSeed.feed[0]);
    }

    // People
    if (path.includes('/api/friends/requests')) {
      return list(DevSeed.requests);
    }
    if (path.includes('/api/friends')) {
      return list(DevSeed.friends);
    }

    // Messaging
    if (path.includes('/api/conversations/start')) {
      return one(DevSeed.conversations[0]);
    }
    if (path.includes('/messages')) {
      return list(DevSeed.messages('dv_c1', DevSeed.maya));
    }
    if (path.includes('/api/conversations')) {
      return list(DevSeed.conversations);
    }

    // Location: never checked in on launch, exactly like the real server path.
    if (path.includes('/api/location/status')) {
      return envelope('{"checked_in":false}');
    }
    if (path.includes('/api/reports')) {
      return envelope('{"reported":true}');
    }

    // Likes, friend requests, blocks, check-in, device token: nothing to read.
    return envelope('{}');
  }
}

/**
 * A fixed fix, so the map and the drop flow work on an emulator with no GPS.
 * Washington Square Park — the same spot the iOS harness used.
 */
class DevLocation implements ILocationService {
  onChange?: (point: GeoPoint) => void;

  private static readonly HERE: GeoPoint = new GeoPoint(40.73083, -73.99750);

  current(): GeoPoint | null {
    return DevLocation.HERE;
  }

  async requestPermission(): Promise<boolean> {
    return true;
  }

  start(): void {
    this.onChange?.(DevLocation.HERE);
  }

  stop(): void {
  }
}

/**
 * Sockets that never dial out. The map still fills, because that is what the
 * users_update frame would have delivered.
 */
class DevSockets implements IWebSocketService {
  isLocationSharingEnabled: boolean = false;
  onNearbyUsers?: (users: MapUser[]) => void;
  onNewDrop?: (drop: Drop) => void;
  onNewChatMessage?: (message: Message) => void;
  onChatError?: (message: string) => void;

  connectToMap(): void {
    // A real socket answers a moment after connecting; so does this.
    setTimeout(() => {
      this.onNearbyUsers?.(MapUser.fromDtoList(DevSockets.mapUsers()));
    }, 400);
  }

  disconnectMap(): void {
  }

  sendLocationUpdate(latitude: number, longitude: number): void {
  }

  connectToChat(conversationId: string): void {
  }

  disconnectChat(): void {
    this.onNewChatMessage = undefined;
    this.onChatError = undefined;
  }

  sendChatMessage(body: string): void {
  }

  sendMarkRead(): void {
  }

  sendDropShare(drop: Drop): void {
  }

  connectToInbox(): void {
  }

  disconnectInbox(): void {
  }

  private static mapUsers(): MapUserDto[] {
    return [
      { user_id: DevSeed.maya.id, display_name: DevSeed.maya.display_name,
        avatar_url: DevSeed.maya.avatar_url, lat: 40.73140, lng: -73.99820,
        active_drop: { track_name: 'Espresso', artist_name: 'Sabrina Carpenter',
          album_art_url: DevSeed.feed[0].album_art_url } },
      { user_id: DevSeed.leo.id, display_name: DevSeed.leo.display_name,
        avatar_url: DevSeed.leo.avatar_url, lat: 40.72980, lng: -73.99610,
        active_drop: { track_name: 'Not Like Us', artist_name: 'Kendrick Lamar',
          album_art_url: DevSeed.feed[1].album_art_url } },
      { user_id: DevSeed.zoe.id, display_name: DevSeed.zoe.display_name,
        avatar_url: DevSeed.zoe.avatar_url, lat: 40.73190, lng: -73.99560 },
      { user_id: DevSeed.diego.id, display_name: DevSeed.diego.display_name,
        avatar_url: DevSeed.diego.avatar_url, lat: 40.72930, lng: -73.99880 },
      { user_id: DevSeed.nina.id, display_name: DevSeed.nina.display_name,
        avatar_url: DevSeed.nina.avatar_url, lat: 40.73060, lng: -73.99420 }
    ];
  }
}
