import { http } from '@kit.NetworkKit';
import { Endpoints } from '../core/net/Endpoints';
import { IHttpClient } from '../core/net/HttpClient';
import { Json } from '../core/net/Json';
import { FriendRequestDto, UserDto } from '../model/Dto';
import { FriendRequest, User } from '../model/User';

export class FriendRepository {
  private api: IHttpClient;

  constructor(api: IHttpClient) {
    this.api = api;
  }

  async friends(): Promise<User[]> {
    const raw: string = await this.api.send(Endpoints.FRIENDS, http.RequestMethod.GET);
    return User.fromDtoList(Json.unwrap<UserDto[]>(raw));
  }

  async requests(): Promise<FriendRequest[]> {
    const raw: string = await this.api.send(Endpoints.FRIEND_REQUESTS, http.RequestMethod.GET);
    return FriendRequest.fromDtoList(Json.unwrap<FriendRequestDto[]>(raw));
  }

  async sendRequest(userId: string): Promise<void> {
    await this.api.send(Endpoints.sendFriendRequest(userId), http.RequestMethod.POST);
  }

  /** Takes the request id, not the sender id. */
  async acceptRequest(requestId: string): Promise<void> {
    await this.api.send(Endpoints.acceptFriendRequest(requestId), http.RequestMethod.POST);
  }

  async removeFriend(userId: string): Promise<void> {
    await this.api.send(Endpoints.removeFriend(userId), http.RequestMethod.DELETE);
  }
}
