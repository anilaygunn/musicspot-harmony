import { http } from '@kit.NetworkKit';
import { Endpoints } from '../core/net/Endpoints';
import { FormPart, IHttpClient } from '../core/net/HttpClient';
import { Json } from '../core/net/Json';
import { Logger } from '../core/util/Logger';
import { Drop } from '../model/Drop';
import { EmbeddedDropDto, UserDto, UserProfileDto } from '../model/Dto';
import { Artist, Song } from '../model/Song';
import { User } from '../model/User';

export class UserProfile {
  user: User;
  drops: Drop[];
  isBlocked: boolean;

  constructor(user: User, drops: Drop[], isBlocked: boolean) {
    this.user = user;
    this.drops = drops;
    this.isBlocked = isBlocked;
  }
}

interface DeviceTokenBody {
  device_token: string;
}

export class UserRepository {
  private api: IHttpClient;

  constructor(api: IHttpClient) {
    this.api = api;
  }

  async submitOnboarding(displayName: string, username: string, bio: string | undefined,
                         avatarJpeg: ArrayBuffer | undefined,
                         artists: Artist[], songs: Song[]): Promise<User> {
    const parts: FormPart[] = [
      { name: 'display_name', value: displayName },
      { name: 'username', value: username }
    ];
    if (bio !== undefined) {
      parts.push({ name: 'bio', value: bio });
    }
    parts.push({ name: 'music_tastes', value: UserRepository.tastesJson(artists, songs) });
    if (avatarJpeg !== undefined) {
      parts.push(UserRepository.avatarPart(avatarJpeg));
    }
    const raw: string = await this.api.upload(Endpoints.ONBOARDING, http.RequestMethod.POST, parts);
    return User.fromDto(Json.unwrap<UserDto>(raw));
  }

  async myProfile(): Promise<UserProfile> {
    const raw: string = await this.api.send(Endpoints.MY_PROFILE, http.RequestMethod.GET);
    return UserRepository.toProfile(Json.unwrap<UserProfileDto>(raw), false);
  }

  async profile(userId: string): Promise<UserProfile> {
    const raw: string = await this.api.send(Endpoints.userProfile(userId), http.RequestMethod.GET);
    return UserRepository.toProfile(Json.unwrap<UserProfileDto>(raw), true);
  }

  async myUser(): Promise<User> {
    const profile: UserProfile = await this.myProfile();
    return profile.user;
  }

  async updateProfile(displayName?: string, username?: string, bio?: string,
                      avatarJpeg?: ArrayBuffer, artists?: Artist[], songs?: Song[]): Promise<User | null> {
    const parts: FormPart[] = [{ name: '_method', value: 'PATCH' }];
    if (displayName !== undefined && displayName.length > 0) {
      parts.push({ name: 'display_name', value: displayName });
    }
    if (username !== undefined && username.length > 0) {
      parts.push({ name: 'username', value: username });
    }
    if (bio !== undefined) {
      parts.push({ name: 'bio', value: bio });
    }
    if (artists !== undefined || songs !== undefined) {
      parts.push({ name: 'music_tastes', value: UserRepository.tastesJson(artists ?? [], songs ?? []) });
    }
    if (avatarJpeg !== undefined) {
      parts.push(UserRepository.avatarPart(avatarJpeg));
    }

    const raw: string = await this.api.upload(Endpoints.UPDATE_PROFILE, http.RequestMethod.POST, parts);
    try {
      return User.fromDto(Json.unwrap<UserDto>(raw));
    } catch (err) {
      Logger.warn('updateProfile response was not a user — keeping local state');
      return null;
    }
  }

  async searchUsers(query: string): Promise<User[]> {
    const raw: string = await this.api.send(Endpoints.searchUsers(query), http.RequestMethod.GET);
    return User.fromDtoList(Json.unwrap<UserDto[]>(raw));
  }

  async deleteAccount(): Promise<void> {
    await this.api.send(Endpoints.DELETE_ACCOUNT, http.RequestMethod.DELETE);
  }

  async registerDeviceToken(token: string): Promise<void> {
    const body: DeviceTokenBody = { device_token: token };
    await this.api.send(Endpoints.DEVICE_TOKEN, http.RequestMethod.PUT, body);
  }

  async unregisterDeviceToken(token: string, bearer: string): Promise<void> {
    const body: DeviceTokenBody = { device_token: token };
    await this.api.sendWithBearer(Endpoints.DEVICE_TOKEN, http.RequestMethod.DELETE, bearer, body);
  }

  async blockUser(userId: string): Promise<void> {
    await this.api.send(Endpoints.block(userId), http.RequestMethod.POST);
  }

  async unblockUser(userId: string): Promise<void> {
    await this.api.send(Endpoints.block(userId), http.RequestMethod.DELETE);
  }

  async blockedUsers(): Promise<User[]> {
    const raw: string = await this.api.send(Endpoints.BLOCKED_USERS, http.RequestMethod.GET);
    return User.fromDtoList(Json.unwrap<UserDto[]>(raw));
  }

  private static toProfile(dto: UserProfileDto, applyFriendStatus: boolean): UserProfile {
    const user: User = User.fromDto(dto.user);
    user.dropCount = dto.drop_count ?? user.dropCount;
    user.friendCount = dto.friend_count ?? user.friendCount;
    if (applyFriendStatus) {
      user.friendStatus = dto.friend_status;
    }
    const embedded: EmbeddedDropDto[] = dto.drops ?? [];
    const drops: Drop[] = embedded.map((d: EmbeddedDropDto) => Drop.fromEmbedded(d, user));
    return new UserProfile(user, drops, dto.is_blocked_by_me ?? false);
  }

  private static tastesJson(artists: Artist[], songs: Song[]): string {
    const tastes: Record<string, string>[] = [];
    for (const artist of artists) {
      const taste: Record<string, string> = {
        'type': 'artist',
        'spotify_id': artist.id,
        'name': artist.name
      };
      const image: string | undefined = artist.imageURL;
      if (image !== undefined && image.length > 0) {
        taste['image_url'] = image;
      }
      tastes.push(taste);
    }
    for (const song of songs) {
      const taste: Record<string, string> = {
        'type': song.type,
        'spotify_id': song.id,
        'name': song.title
      };
      const art: string | undefined = song.albumArtURL;
      if (art !== undefined && art.length > 0) {
        taste['image_url'] = art;
      }
      if (song.artistName.length > 0) {
        taste['artist'] = song.artistName;
      }
      tastes.push(taste);
    }
    return JSON.stringify(tastes);
  }

  private static avatarPart(jpeg: ArrayBuffer): FormPart {
    return { name: 'avatar', data: jpeg, fileName: 'avatar.jpg', contentType: 'image/jpeg' };
  }
}
