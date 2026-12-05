import { DropDto, EmbeddedDropDto, CommentDto, MapUserDto, ActiveDropDto } from './Dto';
import { User } from './User';
import { Song } from './Song';
import { DateUtil } from '../core/util/DateUtil';

export interface DropInit {
  id: string;
  user: User;
  trackName: string;
  artistName: string;
  albumArtUrl?: string;
  spotifyTrackId?: string;
  imageUrl?: string;
  note?: string;
  latitude: number;
  longitude: number;
  locationName?: string;
  likeCount?: number;
  commentCount?: number;
  isLiked?: boolean;
  createdAt: number;
  expiresAt?: number;
}

/**
 * Like/comment counters are mutated optimistically by the feed, so they are
 * @Trace'd; the rest is set once at decode time.
 */
@ObservedV2
export class Drop {
  id: string;
  @Trace user: User;
  trackName: string;
  artistName: string;
  albumArtUrl?: string;
  spotifyTrackId?: string;
  imageUrl?: string;
  note?: string;
  latitude: number;
  longitude: number;
  locationName?: string;
  @Trace likeCount: number;
  @Trace commentCount: number;
  @Trace isLiked: boolean;
  createdAt: number;
  expiresAt?: number;
  /** Built once at decode time (iOS stored it for the same reason). */
  song: Song;

  constructor(init: DropInit) {
    this.id = init.id;
    this.user = init.user;
    this.trackName = init.trackName;
    this.artistName = init.artistName;
    this.albumArtUrl = init.albumArtUrl;
    this.spotifyTrackId = init.spotifyTrackId;
    this.imageUrl = init.imageUrl;
    this.note = init.note;
    this.latitude = init.latitude;
    this.longitude = init.longitude;
    this.locationName = init.locationName;
    this.likeCount = init.likeCount ?? 0;
    this.commentCount = init.commentCount ?? 0;
    this.isLiked = init.isLiked ?? false;
    this.createdAt = init.createdAt;
    this.expiresAt = init.expiresAt;
    this.song = new Song({
      id: init.spotifyTrackId ?? init.id,
      title: init.trackName,
      artistName: init.artistName,
      albumArtURL: init.albumArtUrl,
      type: 'track'
    });
  }

  static fromDto(dto: DropDto): Drop {
    return new Drop({
      id: dto.id,
      user: User.fromDto(dto.user),
      trackName: dto.track_name ?? '',
      artistName: dto.artist_name ?? '',
      albumArtUrl: dto.album_art_url,
      spotifyTrackId: dto.spotify_track_id,
      imageUrl: dto.image_url,
      note: dto.note,
      latitude: dto.latitude ?? 0,
      longitude: dto.longitude ?? 0,
      locationName: dto.location_name,
      likeCount: dto.likes_count ?? 0,
      commentCount: dto.comments_count ?? 0,
      isLiked: dto.liked_by_me ?? false,
      createdAt: DateUtil.parseIso(dto.created_at),
      expiresAt: dto.expires_at !== undefined ? DateUtil.parseIso(dto.expires_at) : undefined
    });
  }

  static fromDtoList(list: DropDto[]): Drop[] {
    return list.map((dto: DropDto) => Drop.fromDto(dto));
  }

  /** Profile responses embed drops without a `user`; inject the profile owner. */
  static fromEmbedded(dto: EmbeddedDropDto, user: User): Drop {
    return new Drop({
      id: dto.id,
      user: user,
      trackName: dto.track_name ?? '',
      artistName: dto.artist_name ?? '',
      albumArtUrl: dto.album_art_url,
      spotifyTrackId: dto.spotify_track_id,
      imageUrl: dto.image_url,
      note: dto.note,
      latitude: dto.latitude ?? 0,
      longitude: dto.longitude ?? 0,
      locationName: dto.location_name,
      likeCount: dto.likes_count ?? 0,
      commentCount: dto.comments_count ?? 0,
      isLiked: dto.liked_by_me ?? false,
      createdAt: DateUtil.parseIso(dto.created_at),
      expiresAt: dto.expires_at !== undefined ? DateUtil.parseIso(dto.expires_at) : undefined
    });
  }

  /** Replaces the embedded user (avatar/display-name refresh) keeping counters. */
  withUser(updated: User): Drop {
    return new Drop({
      id: this.id,
      user: updated,
      trackName: this.trackName,
      artistName: this.artistName,
      albumArtUrl: this.albumArtUrl,
      spotifyTrackId: this.spotifyTrackId,
      imageUrl: this.imageUrl,
      note: this.note,
      latitude: this.latitude,
      longitude: this.longitude,
      locationName: this.locationName,
      likeCount: this.likeCount,
      commentCount: this.commentCount,
      isLiked: this.isLiked,
      createdAt: this.createdAt,
      expiresAt: this.expiresAt
    });
  }
}

export class Comment {
  id: string;
  user: User;
  /** api: body */
  text: string;
  createdAt: number;

  constructor(id: string, user: User, text: string, createdAt: number) {
    this.id = id;
    this.user = user;
    this.text = text;
    this.createdAt = createdAt;
  }

  static fromDto(dto: CommentDto): Comment {
    return new Comment(dto.id, User.fromDto(dto.user), dto.body ?? '',
      DateUtil.parseIso(dto.created_at));
  }

  static fromDtoList(list: CommentDto[]): Comment[] {
    return list.map((dto: CommentDto) => Comment.fromDto(dto));
  }

  /** Optimistic comments carry a temp id, shown dimmed until the POST returns. */
  get isPending(): boolean {
    return this.id.startsWith('temp_');
  }
}

export interface FeedPage {
  drops: Drop[];
  hasMore: boolean;
}

/** Decoded from the map socket's users_update frame. */
export class MapUser {
  id: string;
  user: User;
  latitude: number;
  longitude: number;
  currentDrop?: Drop;

  constructor(id: string, user: User, latitude: number, longitude: number, currentDrop?: Drop) {
    this.id = id;
    this.user = user;
    this.latitude = latitude;
    this.longitude = longitude;
    this.currentDrop = currentDrop;
  }

  static fromDto(dto: MapUserDto): MapUser {
    const user: User = new User({
      id: dto.user_id,
      displayName: dto.display_name ?? '',
      profileImageURL: dto.avatar_url
    });
    let active: Drop | undefined = undefined;
    const info: ActiveDropDto | undefined = dto.active_drop;
    if (info !== undefined) {
      active = new Drop({
        id: `${dto.user_id}_active`,
        user: user,
        trackName: info.track_name ?? '',
        artistName: info.artist_name ?? '',
        albumArtUrl: info.album_art_url,
        latitude: dto.lat,
        longitude: dto.lng,
        createdAt: Date.now()
      });
    }
    return new MapUser(dto.user_id, user, dto.lat, dto.lng, active);
  }

  static fromDtoList(list: MapUserDto[]): MapUser[] {
    return list.map((dto: MapUserDto) => MapUser.fromDto(dto));
  }
}
