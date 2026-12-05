import { SongDto, ArtistDto } from './Dto';

export interface SongInit {
  id: string;
  title: string;
  artistName: string;
  albumName?: string;
  albumArtURL?: string;
  /** api: preview_url — reused as the "listen" link, as on iOS. */
  spotifyDeepLink?: string;
  type?: string;
}

export class Song {
  id: string;
  title: string;
  artistName: string;
  albumName?: string;
  albumArtURL?: string;
  spotifyDeepLink?: string;
  type: string;

  constructor(init: SongInit) {
    this.id = init.id;
    this.title = init.title;
    this.artistName = init.artistName;
    this.albumName = init.albumName;
    this.albumArtURL = init.albumArtURL;
    this.spotifyDeepLink = init.spotifyDeepLink;
    this.type = init.type ?? 'track';
  }

  static fromDto(dto: SongDto): Song {
    return new Song({
      id: dto.spotify_id ?? '',
      title: dto.name ?? '',
      artistName: dto.artist ?? '',
      albumName: dto.album,
      albumArtURL: dto.image_url,
      spotifyDeepLink: dto.preview_url,
      type: dto.type ?? 'track'
    });
  }

  static fromDtoList(list: SongDto[]): Song[] {
    return list.map((dto: SongDto) => Song.fromDto(dto));
  }

  /** Shape used for the music_tastes form field and for local drafts. */
  toDto(): SongDto {
    return {
      spotify_id: this.id,
      name: this.title,
      artist: this.artistName,
      album: this.albumName,
      image_url: this.albumArtURL,
      preview_url: this.spotifyDeepLink,
      type: this.type
    };
  }
}

export class Artist {
  id: string;
  name: string;
  imageURL?: string;

  constructor(id: string, name: string, imageURL?: string) {
    this.id = id;
    this.name = name;
    this.imageURL = imageURL;
  }

  static fromDto(dto: ArtistDto): Artist {
    return new Artist(dto.spotify_id ?? '', dto.name ?? '', dto.image_url);
  }

  static fromDtoList(list: ArtistDto[]): Artist[] {
    return list.map((dto: ArtistDto) => Artist.fromDto(dto));
  }

  toDto(): ArtistDto {
    return { spotify_id: this.id, name: this.name, image_url: this.imageURL };
  }
}
