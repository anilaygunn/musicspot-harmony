import { UserDto, MusicTasteDto, FriendRequestDto } from './Dto';
import { Artist, Song } from './Song';
import { DateUtil } from '../core/util/DateUtil';

export class MusicTasteItem {
  /** "artist" or "track" */
  type: string;
  spotifyId: string;
  name: string;
  imageUrl?: string;
  /** Tracks only. */
  artist?: string;

  constructor(type: string, spotifyId: string, name: string, imageUrl?: string, artist?: string) {
    this.type = type;
    this.spotifyId = spotifyId;
    this.name = name;
    this.imageUrl = imageUrl;
    this.artist = artist;
  }

  static fromDto(dto: MusicTasteDto): MusicTasteItem {
    return new MusicTasteItem(dto.type ?? 'track', dto.spotify_id ?? '', dto.name ?? '',
      dto.image_url, dto.artist);
  }

  static fromDtoList(list: MusicTasteDto[]): MusicTasteItem[] {
    return list.map((dto: MusicTasteDto) => MusicTasteItem.fromDto(dto));
  }

  toDto(): MusicTasteDto {
    return {
      type: this.type,
      spotify_id: this.spotifyId,
      name: this.name,
      image_url: this.imageUrl,
      artist: this.artist
    };
  }
}

export interface UserInit {
  id: string;
  email?: string;
  displayName?: string;
  username?: string;
  bio?: string;
  profileImageURL?: string;
  friendCount?: number;
  dropCount?: number;
  friendStatus?: string;
  musicTastes?: MusicTasteItem[];
}

/**
 * @ObservedV2 + @Trace: the profile screen and the embedded user inside drops
 * are patched in place (avatar change, friend count), and V2 needs the fields
 * marked to propagate those mutations into the UI.
 */
@ObservedV2
export class User {
  id: string;
  email?: string;
  @Trace displayName: string;
  @Trace username: string;
  @Trace bio?: string;
  /** api: avatar_url */
  @Trace profileImageURL?: string;
  @Trace friendCount: number;
  @Trace dropCount: number;
  /** "friends" | "request_sent" | "request_received" | undefined */
  @Trace friendStatus?: string;
  @Trace musicTastes?: MusicTasteItem[];

  constructor(init: UserInit) {
    this.id = init.id;
    this.email = init.email;
    this.displayName = init.displayName ?? '';
    this.username = init.username ?? '';
    this.bio = init.bio;
    this.profileImageURL = init.profileImageURL;
    this.friendCount = init.friendCount ?? 0;
    this.dropCount = init.dropCount ?? 0;
    this.friendStatus = init.friendStatus;
    this.musicTastes = init.musicTastes;
  }

  get isFriend(): boolean {
    return this.friendStatus === 'friends';
  }

  get hasPendingRequest(): boolean {
    return this.friendStatus === 'request_sent';
  }

  get hasReceivedRequest(): boolean {
    return this.friendStatus === 'request_received';
  }

  get favoriteArtists(): Artist[] {
    const tastes: MusicTasteItem[] | undefined = this.musicTastes;
    if (tastes === undefined) {
      return [];
    }
    return tastes.filter((item: MusicTasteItem) => item.type === 'artist')
      .map((item: MusicTasteItem) => new Artist(item.spotifyId, item.name, item.imageUrl));
  }

  get favoriteTracks(): Song[] {
    const tastes: MusicTasteItem[] | undefined = this.musicTastes;
    if (tastes === undefined) {
      return [];
    }
    return tastes.filter((item: MusicTasteItem) => item.type === 'track')
      .map((item: MusicTasteItem) => new Song({
        id: item.spotifyId,
        title: item.name,
        artistName: item.artist ?? '',
        albumArtURL: item.imageUrl,
        type: 'track'
      }));
  }

  static fromDto(dto: UserDto): User {
    return new User({
      id: dto.id,
      email: dto.email,
      displayName: dto.display_name ?? '',
      username: dto.username ?? '',
      bio: dto.bio,
      profileImageURL: dto.avatar_url,
      friendCount: dto.friend_count ?? 0,
      dropCount: dto.drop_count ?? 0,
      friendStatus: dto.friend_status,
      musicTastes: dto.music_tastes !== undefined
        ? MusicTasteItem.fromDtoList(dto.music_tastes)
        : undefined
    });
  }

  static fromDtoList(list: UserDto[]): User[] {
    return list.map((dto: UserDto) => User.fromDto(dto));
  }

  /** Used for the local blocked-users cache. */
  toDto(): UserDto {
    return {
      id: this.id,
      email: this.email,
      display_name: this.displayName,
      username: this.username,
      bio: this.bio,
      avatar_url: this.profileImageURL,
      friend_count: this.friendCount,
      drop_count: this.dropCount,
      friend_status: this.friendStatus,
      music_tastes: this.musicTastes?.map((item: MusicTasteItem) => item.toDto())
    };
  }

  copy(): User {
    return new User({
      id: this.id,
      email: this.email,
      displayName: this.displayName,
      username: this.username,
      bio: this.bio,
      profileImageURL: this.profileImageURL,
      friendCount: this.friendCount,
      dropCount: this.dropCount,
      friendStatus: this.friendStatus,
      musicTastes: this.musicTastes
    });
  }
}

export class FriendRequest {
  id: string;
  /** API sends "user"; kept as `sender` to match the iOS view code. */
  sender: User;
  createdAt: number;

  constructor(id: string, sender: User, createdAt: number) {
    this.id = id;
    this.sender = sender;
    this.createdAt = createdAt;
  }

  static fromDto(dto: FriendRequestDto): FriendRequest {
    return new FriendRequest(dto.id, User.fromDto(dto.user), DateUtil.parseIso(dto.created_at));
  }

  static fromDtoList(list: FriendRequestDto[]): FriendRequest[] {
    return list.map((dto: FriendRequestDto) => FriendRequest.fromDto(dto));
  }
}

/** Shared by onboarding and edit-profile, identical rules to the iOS build. */
export class UsernameRule {
  static readonly MIN_LENGTH: number = 3;
  static readonly MAX_LENGTH: number = 20;
  private static readonly ALLOWED: string = 'abcdefghijklmnopqrstuvwxyz0123456789_.';

  /** Lowercases, strips disallowed characters, caps at MAX_LENGTH. */
  static sanitized(raw: string): string {
    let out: string = '';
    const lower: string = raw.toLowerCase();
    for (const ch of lower) {
      if (UsernameRule.ALLOWED.includes(ch)) {
        out += ch;
      }
    }
    return out.substring(0, UsernameRule.MAX_LENGTH);
  }

  static isValid(username: string): boolean {
    if (username.length < UsernameRule.MIN_LENGTH || username.length > UsernameRule.MAX_LENGTH) {
      return false;
    }
    for (const ch of username) {
      if (!UsernameRule.ALLOWED.includes(ch)) {
        return false;
      }
    }
    return true;
  }
}
