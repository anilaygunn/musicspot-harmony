/**
 * Wire shapes exactly as the MusicSpot backend sends them (snake_case).
 *
 * The iOS build leaned on JSONDecoder's .convertFromSnakeCase plus per-model
 * CodingKeys; here the DTOs keep the server's names and the model classes own
 * the mapping, so every default and fallback stays explicit and testable.
 */

export interface Meta {
  page?: number;
  has_more?: boolean;
  total?: number;
}

/** { "data": T, "meta": {...} } */
export interface Envelope<T> {
  data: T;
  meta?: Meta;
}

export interface ErrorBody {
  error?: boolean;
  code?: string;
  message?: string;
  /** Laravel-style validation payload: { "errors": { "avatar": ["too big"] } } */
  errors?: Record<string, string[]>;
}

export interface MusicTasteDto {
  type?: string;
  spotify_id?: string;
  name?: string;
  image_url?: string;
  artist?: string;
}

export interface UserDto {
  id: string;
  email?: string;
  display_name?: string;
  username?: string;
  bio?: string;
  avatar_url?: string;
  friend_count?: number;
  drop_count?: number;
  friend_status?: string;
  music_tastes?: MusicTasteDto[];
}

export interface ArtistDto {
  spotify_id?: string;
  name?: string;
  image_url?: string;
}

export interface SongDto {
  spotify_id?: string;
  name?: string;
  artist?: string;
  album?: string;
  image_url?: string;
  preview_url?: string;
  type?: string;
}

export interface DropDto {
  id: string;
  user: UserDto;
  track_name?: string;
  artist_name?: string;
  album_art_url?: string;
  spotify_track_id?: string;
  image_url?: string;
  note?: string;
  latitude?: number;
  longitude?: number;
  location_name?: string;
  likes_count?: number;
  comments_count?: number;
  liked_by_me?: boolean;
  created_at?: string;
  expires_at?: string;
}

/** Drops embedded in a profile response carry no `user` field. */
export interface EmbeddedDropDto {
  id: string;
  track_name?: string;
  artist_name?: string;
  album_art_url?: string;
  spotify_track_id?: string;
  image_url?: string;
  note?: string;
  latitude?: number;
  longitude?: number;
  location_name?: string;
  likes_count?: number;
  comments_count?: number;
  liked_by_me?: boolean;
  created_at?: string;
  expires_at?: string;
}

export interface UserProfileDto {
  user: UserDto;
  drop_count?: number;
  friend_count?: number;
  friend_status?: string;
  is_blocked_by_me?: boolean;
  drops?: EmbeddedDropDto[];
}

export interface CommentDto {
  id: string;
  user: UserDto;
  body?: string;
  created_at?: string;
}

export interface FriendRequestDto {
  id: string;
  /** The API calls it "user"; the app calls it "sender". */
  user: UserDto;
  created_at?: string;
}

export interface AuthResponseDto {
  token: string;
  user: UserDto;
  is_new_user?: boolean;
}

export interface CheckInStatusDto {
  checked_in?: boolean;
}

export interface ReportedDto {
  reported?: boolean;
}

export interface SenderRefDto {
  id: string;
}

export interface DropMetadataDto {
  drop_id?: string;
  track_name?: string;
  artist_name?: string;
  album_art_url?: string;
}

export interface MessageDto {
  id: string;
  body?: string;
  /** REST: nested sender object. WS new_message: flat sender_id. */
  sender?: SenderRefDto;
  sender_id?: string;
  type?: string;
  metadata?: DropMetadataDto;
  created_at?: string;
  conversation_id?: string;
}

export interface OtherUserDto {
  id: string;
  username?: string;
  display_name?: string;
  avatar_url?: string;
  is_friend?: boolean;
}

export interface ConversationDto {
  id: string;
  other_user?: OtherUserDto;
  participants?: UserDto[];
  last_message?: MessageDto;
  unread_count?: number;
}

export interface ActiveDropDto {
  track_name?: string;
  artist_name?: string;
  album_art_url?: string;
}

/** users_update payload entry from the map socket. */
export interface MapUserDto {
  user_id: string;
  display_name?: string;
  avatar_url?: string;
  lat: number;
  lng: number;
  active_drop?: ActiveDropDto;
}

/** Socket frames. The `type` field discriminates. */
export interface SocketFrame {
  type?: string;
  code?: string;
  message?: string;
  users?: MapUserDto[];
  drop?: DropDto;
}

export interface SocketMessageFrame {
  type?: string;
  message?: MessageDto;
}
