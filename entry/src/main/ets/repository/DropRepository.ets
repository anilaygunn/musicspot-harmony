import { http } from '@kit.NetworkKit';
import { Endpoints } from '../core/net/Endpoints';
import { FormPart, IHttpClient } from '../core/net/HttpClient';
import { Json } from '../core/net/Json';
import { Comment, Drop, FeedPage } from '../model/Drop';
import { CommentDto, DropDto, Envelope } from '../model/Dto';

interface CommentBody {
  body: string;
}

export class DropRepository {
  private api: IHttpClient;

  constructor(api: IHttpClient) {
    this.api = api;
  }

  // MARK: - Drops

  /** multipart because of the optional photo; the song is sent by Spotify id. */
  async createDrop(spotifyTrackId: string, note: string | undefined,
                   latitude: number, longitude: number,
                   imageJpeg?: ArrayBuffer): Promise<Drop> {
    const parts: FormPart[] = [
      { name: 'spotify_track_id', value: spotifyTrackId },
      { name: 'latitude', value: `${latitude}` },
      { name: 'longitude', value: `${longitude}` }
    ];
    if (note !== undefined) {
      parts.push({ name: 'note', value: note });
    }
    if (imageJpeg !== undefined) {
      parts.push({ name: 'image', data: imageJpeg, fileName: 'image.jpg', contentType: 'image/jpeg' });
    }
    const raw: string = await this.api.upload(Endpoints.CREATE_DROP, http.RequestMethod.POST, parts);
    return Drop.fromDto(Json.unwrap<DropDto>(raw));
  }

  async getDrop(dropId: string): Promise<Drop> {
    const raw: string = await this.api.send(Endpoints.drop(dropId), http.RequestMethod.GET);
    return Drop.fromDto(Json.unwrap<DropDto>(raw));
  }

  async deleteDrop(dropId: string): Promise<void> {
    await this.api.send(Endpoints.drop(dropId), http.RequestMethod.DELETE);
  }

  async nearbyDrops(latitude: number, longitude: number, radiusKm: number = 5): Promise<Drop[]> {
    const raw: string = await this.api.send(Endpoints.nearbyDrops(latitude, longitude, radiusKm),
      http.RequestMethod.GET);
    return Drop.fromDtoList(Json.unwrap<DropDto[]>(raw));
  }

  // MARK: - Likes (same path, POST adds / DELETE removes)

  async like(dropId: string): Promise<void> {
    await this.api.send(Endpoints.like(dropId), http.RequestMethod.POST);
  }

  async unlike(dropId: string): Promise<void> {
    await this.api.send(Endpoints.like(dropId), http.RequestMethod.DELETE);
  }

  // MARK: - Feed

  /** The only paged response whose meta the app reads for "load more". */
  async feed(page: number = 1): Promise<FeedPage> {
    const raw: string = await this.api.send(Endpoints.feed(page), http.RequestMethod.GET);
    const envelope: Envelope<DropDto[]> = Json.envelope<DropDto[]>(raw);
    const result: FeedPage = {
      drops: Drop.fromDtoList(envelope.data),
      hasMore: envelope.meta?.has_more ?? false
    };
    return result;
  }

  // MARK: - Comments

  async comments(dropId: string, page: number = 1): Promise<Comment[]> {
    const raw: string = await this.api.send(Endpoints.comments(dropId, page), http.RequestMethod.GET);
    return Comment.fromDtoList(Json.unwrap<CommentDto[]>(raw));
  }

  async postComment(dropId: string, text: string): Promise<Comment> {
    const body: CommentBody = { body: text };
    const raw: string = await this.api.send(Endpoints.postComment(dropId), http.RequestMethod.POST, body);
    return Comment.fromDto(Json.unwrap<CommentDto>(raw));
  }

  async deleteComment(dropId: string, commentId: string): Promise<void> {
    await this.api.send(Endpoints.deleteComment(dropId, commentId), http.RequestMethod.DELETE);
  }
}
