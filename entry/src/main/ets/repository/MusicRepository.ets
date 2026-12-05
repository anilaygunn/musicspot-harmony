import { http } from '@kit.NetworkKit';
import { Endpoints } from '../core/net/Endpoints';
import { IHttpClient } from '../core/net/HttpClient';
import { Json } from '../core/net/Json';
import { ArtistDto, SongDto } from '../model/Dto';
import { Artist, Song } from '../model/Song';

/** Spotify search proxied by the backend. */
export class MusicRepository {
  private api: IHttpClient;

  constructor(api: IHttpClient) {
    this.api = api;
  }

  async searchArtists(query: string): Promise<Artist[]> {
    const raw: string = await this.api.send(Endpoints.searchMusic(query, 'artist'), http.RequestMethod.GET);
    return Artist.fromDtoList(Json.unwrap<ArtistDto[]>(raw));
  }

  async searchMusic(query: string, type: string = 'track'): Promise<Song[]> {
    const raw: string = await this.api.send(Endpoints.searchMusic(query, type), http.RequestMethod.GET);
    return Song.fromDtoList(Json.unwrap<SongDto[]>(raw));
  }

  async getTrack(spotifyId: string): Promise<Song> {
    const raw: string = await this.api.send(Endpoints.track(spotifyId), http.RequestMethod.GET);
    return Song.fromDto(Json.unwrap<SongDto>(raw));
  }
}
