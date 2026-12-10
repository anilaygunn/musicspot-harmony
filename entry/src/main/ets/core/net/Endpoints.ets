export class ApiConfig {
  static readonly BASE_URL: string = 'https://api.bopspot.app';
  static readonly WS_BASE_URL: string = 'wss://api.bopspot.app/ws';
  static readonly TIMEOUT_MS: number = 30_000;
  static readonly UPLOAD_TIMEOUT_MS: number = 60_000;
}

function q(value: string): string {
  return encodeURIComponent(value);
}

export class Endpoints {
  static readonly SEND_OTP: string = '/api/auth/send-otp';
  static readonly VERIFY_OTP: string = '/api/auth/verify-otp';

  static readonly ONBOARDING: string = '/api/users/onboarding';
  static readonly MY_PROFILE: string = '/api/users/me';
  static readonly UPDATE_PROFILE: string = '/api/users/me';
  static readonly DEVICE_TOKEN: string = '/api/users/device-token';
  static readonly DELETE_ACCOUNT: string = '/api/users/me';
  static readonly BLOCKED_USERS: string = '/api/users/blocked';

  static searchUsers(query: string): string {
    return `/api/users/search?q=${q(query)}`;
  }

  static userProfile(id: string): string {
    return `/api/users/${id}`;
  }

  static userDrops(userId: string): string {
    return `/api/users/${userId}/drops`;
  }

  static block(userId: string): string {
    return `/api/users/${userId}/block`;
  }

  static searchMusic(query: string, type: string): string {
    return `/api/music/search?q=${q(query)}&type=${q(type)}`;
  }

  static track(spotifyId: string): string {
    return `/api/music/track/${spotifyId}`;
  }

  static readonly CREATE_DROP: string = '/api/drops/create';

  static drop(id: string): string {
    return `/api/drops/${id}`;
  }

  static nearbyDrops(lat: number, lng: number, radiusKm: number): string {
    return `/api/drops/nearby?lat=${lat}&lng=${lng}&radius_km=${radiusKm}`;
  }

  static like(dropId: string): string {
    return `/api/drops/${dropId}/like`;
  }

  static comments(dropId: string, page: number): string {
    return `/api/drops/${dropId}/comments?page=${page}`;
  }

  static postComment(dropId: string): string {
    return `/api/drops/${dropId}/comments`;
  }

  static deleteComment(dropId: string, commentId: string): string {
    return `/api/drops/${dropId}/comments/${commentId}`;
  }

  static feed(page: number): string {
    return `/api/feed?page=${page}`;
  }

  static readonly FRIENDS: string = '/api/friends';
  static readonly FRIEND_REQUESTS: string = '/api/friends/requests';

  static sendFriendRequest(userId: string): string {
    return `/api/friends/request/${userId}`;
  }

  static acceptFriendRequest(requestId: string): string {
    return `/api/friends/accept/${requestId}`;
  }

  static removeFriend(userId: string): string {
    return `/api/friends/${userId}`;
  }

  static readonly CHECK_IN: string = '/api/location/checkin';
  static readonly CHECK_IN_STATUS: string = '/api/location/status';

  static readonly CONVERSATIONS: string = '/api/conversations';
  static readonly START_CONVERSATION: string = '/api/conversations/start';

  static messages(conversationId: string, beforeId?: string): string {
    const base: string = `/api/conversations/${conversationId}/messages`;
    return beforeId !== undefined ? `${base}?before_id=${q(beforeId)}` : base;
  }

  static readonly REPORT: string = '/api/reports';
}

export class WsEndpoints {
  static map(token: string): string {
    return `${ApiConfig.WS_BASE_URL}/map?token=${q(token)}`;
  }

  static chat(conversationId: string, token: string): string {
    return `${ApiConfig.WS_BASE_URL}/messages?conversation_id=${q(conversationId)}&token=${q(token)}`;
  }

  static inbox(token: string): string {
    return `${ApiConfig.WS_BASE_URL}/messages?token=${q(token)}`;
  }
}
