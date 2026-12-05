import { ArtistDto, CommentDto, ConversationDto, DropDto, EmbeddedDropDto, FriendRequestDto,
  MessageDto, MusicTasteDto, SongDto, UserDto } from '../model/Dto';

/** One catalogue entry; artwork comes from the public iTunes image CDN. */
interface Track {
  title: string;
  artist: string;
  album: string;
  art: string;
}

function minutesAgo(minutes: number): string {
  return new Date(Date.now() - minutes * 60_000).toISOString();
}

function avatar(path: string): string {
  return `https://randomuser.me/api/portraits/${path}.jpg`;
}

const ART: string = 'https://is1-ssl.mzstatic.com/image/thumb';

const TRACKS: Track[] = [
  { title: 'Espresso', artist: 'Sabrina Carpenter', album: "Short n' Sweet",
    art: `${ART}/Music221/v4/a1/1c/ca/a11ccab6-7d4c-e041-d028-998bcebeb709/24UMGIM61704.rgb.jpg/600x600bb.jpg` },
  { title: 'BIRDS OF A FEATHER', artist: 'Billie Eilish', album: 'HIT ME HARD AND SOFT',
    art: `${ART}/Music211/v4/92/9f/69/929f69f1-9977-3a44-d674-11f70c852d1b/24UMGIM36186.rgb.jpg/600x600bb.jpg` },
  { title: 'Not Like Us', artist: 'Kendrick Lamar', album: 'Not Like Us - Single',
    art: `${ART}/Music221/v4/31/3a/3f/313a3fbc-bb8f-80c7-b5a2-e226869a38cd/24UMGIM51924.rgb.jpg/600x600bb.jpg` },
  { title: '360', artist: 'Charli xcx', album: '360 - Single',
    art: `${ART}/Music211/v4/7e/d5/09/7ed50926-eadd-40a8-cf87-85c17f212bb4/075679634283.jpg/600x600bb.jpg` },
  { title: 'Good Luck, Babe!', artist: 'Chappell Roan', album: 'Good Luck, Babe! - Single',
    art: `${ART}/Music221/v4/29/a7/c4/29a7c478-351d-25eb-a116-3e68118cdab8/24UMGIM31246.rgb.jpg/600x600bb.jpg` },
  { title: 'Blinding Lights', artist: 'The Weeknd', album: 'Blinding Lights - Single',
    art: `${ART}/Music125/v4/a6/6e/bf/a66ebf79-5008-8948-b352-a790fc87446b/19UM1IM04638.rgb.jpg/600x600bb.jpg` },
  { title: 'Snooze', artist: 'SZA', album: 'SOS',
    art: `${ART}/Music122/v4/62/93/13/6293132e-20ff-67ab-3d1f-96bb6797a6ba/196589564955.jpg/600x600bb.jpg` },
  { title: 'Bad Habit', artist: 'Steve Lacy', album: 'Gemini Rights',
    art: `${ART}/Music221/v4/41/cf/77/41cf7744-535f-3679-0ca6-c1b8d3f98c8f/196874557266.jpg/600x600bb.jpg` },
  { title: 'Sunflower', artist: 'Post Malone & Swae Lee', album: 'Spider-Man: Into the Spider-Verse',
    art: `${ART}/Music125/v4/4b/30/2c/4b302cb6-7a14-5464-4e97-0577e9d0be49/18UMGIM82277.rgb.jpg/600x600bb.jpg` },
  { title: 'Pink + White', artist: 'Frank Ocean', album: 'Blonde',
    art: `${ART}/Music115/v4/bb/45/68/bb4568f3-68cd-619d-fbcb-4e179916545d/BlondCover-Final.jpg/600x600bb.jpg` },
  { title: '(It Goes Like) Nanana', artist: 'Peggy Gou', album: '(It Goes Like) Nanana - Single',
    art: `${ART}/Music126/v4/29/f6/3b/29f63b48-7297-934e-4ae4-c8c279412c33/191404137420.png/600x600bb.jpg` },
  { title: 'Houdini', artist: 'Dua Lipa', album: 'Houdini - Single',
    art: `${ART}/Music116/v4/dd/af/ea/ddafeab5-797a-5b6f-7735-f96c537b45e0/5054197894091.jpg/600x600bb.jpg` },
  { title: 'Too Sweet', artist: 'Hozier', album: 'Unheard - EP',
    art: `${ART}/Music211/v4/98/80/95/98809581-4a0e-68a6-04de-b72492e35939/196871908191.jpg/600x600bb.jpg` },
  { title: 'Paint The Town Red', artist: 'Doja Cat', album: 'Paint The Town Red - Single',
    art: `${ART}/Music126/v4/05/a1/62/05a162ca-d0f8-462a-a033-474a019e506f/196871274111.jpg/600x600bb.jpg` },
  { title: 'Die With A Smile', artist: 'Lady Gaga & Bruno Mars', album: 'Die With A Smile - Single',
    art: `${ART}/Music221/v4/11/ae/f2/11aef294-f57c-bab9-c9fc-529162984e62/24UMGIM85348.rgb.jpg/600x600bb.jpg` },
  { title: 'luther', artist: 'Kendrick Lamar & SZA', album: 'GNX',
    art: `${ART}/Music211/v4/50/c2/cc/50c2cc95-3658-9417-0d4b-831abde44ba1/24UM1IM28978.rgb.jpg/600x600bb.jpg` }
];

function person(id: string, name: string, username: string, portrait: string,
                friends: boolean, friendCount: number, dropCount: number): UserDto {
  const dto: UserDto = {
    id: id,
    display_name: name,
    username: username,
    avatar_url: avatar(portrait),
    friend_count: friendCount,
    drop_count: dropCount
  };
  if (friends) {
    dto.friend_status = 'friends';
  }
  return dto;
}

function taste(type: string, id: string, name: string, art: string, artist?: string): MusicTasteDto {
  const dto: MusicTasteDto = { type: type, spotify_id: id, name: name, image_url: art };
  if (artist !== undefined) {
    dto.artist = artist;
  }
  return dto;
}

/** Seeded people and content, ported from the iOS screenshot harness. */
export class DevSeed {
  static readonly maya: UserDto = person('dv_maya', 'Maya Chen', 'mayachen', 'women/65', true, 34, 12);
  static readonly leo: UserDto = person('dv_leo', 'Leo Park', 'leopark', 'men/32', true, 51, 22);
  static readonly zoe: UserDto = person('dv_zoe', 'Zoe Martin', 'zoemartin', 'women/68', true, 27, 8);
  static readonly diego: UserDto = person('dv_diego', 'Diego Torres', 'diegotorres', 'men/75', true, 43, 17);
  static readonly nina: UserDto = person('dv_nina', 'Nina Kaya', 'ninakaya', 'women/90', true, 38, 14);
  static readonly sam: UserDto = person('dv_sam', 'Sam Rivera', 'samrivera', 'men/18', true, 19, 6);
  static readonly ava: UserDto = person('dv_ava', 'Ava Brooks', 'avabrooks', 'women/12', false, 22, 9);
  static readonly jonas: UserDto = person('dv_jonas', 'Jonas Weber', 'jonasweber', 'men/45', false, 31, 11);

  /** The signed-in account. */
  static readonly me: UserDto = {
    id: 'dv_me',
    email: 'alex@bopspot.app',
    display_name: 'Alex Kim',
    username: 'alexkim',
    bio: 'chasing songs around the city 🎧',
    avatar_url: avatar('men/86'),
    friend_count: 48,
    drop_count: 12,
    music_tastes: [
      taste('artist', 'dv_a1', 'The Weeknd', TRACKS[5].art),
      taste('artist', 'dv_a2', 'Kendrick Lamar', TRACKS[15].art),
      taste('artist', 'dv_a3', 'Billie Eilish', TRACKS[1].art),
      taste('track', 'dv_t1', 'Blinding Lights', TRACKS[5].art, 'The Weeknd'),
      taste('track', 'dv_t2', 'luther', TRACKS[15].art, 'Kendrick Lamar & SZA'),
      taste('track', 'dv_t3', 'Pink + White', TRACKS[9].art, 'Frank Ocean')
    ]
  };

  static readonly friends: UserDto[] = [DevSeed.maya, DevSeed.leo, DevSeed.zoe,
    DevSeed.diego, DevSeed.nina, DevSeed.sam];

  static readonly requests: FriendRequestDto[] = [
    { id: 'dv_req_1', user: DevSeed.ava, created_at: minutesAgo(40) },
    { id: 'dv_req_2', user: DevSeed.jonas, created_at: minutesAgo(180) }
  ];

  static readonly songs: SongDto[] = TRACKS.map((t: Track, i: number) => {
    const dto: SongDto = {
      spotify_id: `dv_song_${i}`,
      name: t.title,
      artist: t.artist,
      album: t.album,
      image_url: t.art,
      type: 'track'
    };
    return dto;
  });

  static readonly artists: ArtistDto[] = TRACKS.slice(0, 8).map((t: Track, i: number) => {
    const dto: ArtistDto = { spotify_id: `dv_artist_${i}`, name: t.artist, image_url: t.art };
    return dto;
  });

  static readonly feed: DropDto[] = [
    DevSeed.drop(1, DevSeed.maya, 0, 'morning coffee run anthem ☕️', 40.73140, -73.99820,
      'Washington Square Park', 128, 14, true, 24),
    DevSeed.drop(2, DevSeed.leo, 2, 'this beat owns the whole block', 40.72980, -73.99610,
      'SoHo, New York', 342, 41, false, 51),
    DevSeed.drop(3, DevSeed.zoe, 1, 'golden hour walk, this on repeat 🌇', 40.73190, -73.99560,
      'West Village', 96, 9, true, 87),
    DevSeed.drop(4, DevSeed.diego, 15, 'windows down, volume up', 40.72930, -73.99880,
      'Lower East Side', 210, 18, false, 132),
    DevSeed.drop(5, DevSeed.nina, 10, 'pregame starts NOW', 40.73060, -73.99420,
      'East Village', 173, 22, false, 165),
    DevSeed.drop(6, DevSeed.sam, 9, 'sunday reset vibes', 40.73230, -73.99930,
      'Bleecker Street', 64, 6, false, 214),
    DevSeed.drop(7, DevSeed.ava, 4, 'screaming this on my walk home', 40.72890, -73.99530,
      'NoHo, New York', 151, 12, true, 260),
    DevSeed.drop(8, DevSeed.jonas, 7, undefined, 40.73010, -74.00080,
      'Greenwich Village', 88, 7, false, 305)
  ];

  static readonly myDrops: DropDto[] = [
    DevSeed.drop(20, DevSeed.me, 5, 'night drive essential', 40.73100, -73.99700,
      'Washington Square Park', 74, 8, false, 45),
    DevSeed.drop(21, DevSeed.me, 12, "can't skip this one", 40.72950, -73.99750,
      'SoHo, New York', 52, 4, false, 480),
    DevSeed.drop(22, DevSeed.me, 14, undefined, 40.73180, -73.99640,
      'West Village', 39, 3, false, 960)
  ];

  /** Nearby on the map: the feed's tail plus one of my own. */
  static readonly nearby: DropDto[] = [DevSeed.feed[5], DevSeed.feed[6], DevSeed.feed[7],
    DevSeed.myDrops[0]];

  static readonly conversations: ConversationDto[] = [
    DevSeed.conversation('dv_c1', DevSeed.maya, 'this song is stuck in my head now 😭', false, 2, 4),
    DevSeed.conversation('dv_c2', DevSeed.nina, "come to washington sq, someone's playing house",
      false, 1, 26),
    DevSeed.conversation('dv_c3', DevSeed.leo, 'that set was unreal', false, 0, 73),
    DevSeed.conversation('dv_c4', DevSeed.zoe, 'same spot tomorrow?', true, 0, 190),
    DevSeed.conversation('dv_c5', DevSeed.ava, 'hey! saw your drop at the park', false, 1, 320)
  ];

  static readonly comments: CommentDto[] = [
    { id: 'dv_cm_1', user: DevSeed.leo, body: 'this is the one 🔥', created_at: minutesAgo(12) },
    { id: 'dv_cm_2', user: DevSeed.zoe, body: 'adding to my list right now', created_at: minutesAgo(31) },
    { id: 'dv_cm_3', user: DevSeed.nina, body: 'where was this?', created_at: minutesAgo(64) }
  ];

  /** Embedded drops carry no user — the profile response injects the parent. */
  static embeddedDrops(): EmbeddedDropDto[] {
    return DevSeed.myDrops.map((d: DropDto) => {
      const dto: EmbeddedDropDto = {
        id: d.id,
        track_name: d.track_name,
        artist_name: d.artist_name,
        album_art_url: d.album_art_url,
        spotify_track_id: d.spotify_track_id,
        note: d.note,
        latitude: d.latitude,
        longitude: d.longitude,
        location_name: d.location_name,
        likes_count: d.likes_count,
        comments_count: d.comments_count,
        liked_by_me: d.liked_by_me,
        created_at: d.created_at
      };
      return dto;
    });
  }

  static messages(conversationId: string, other: UserDto): MessageDto[] {
    return [
      { id: `${conversationId}_m1`, body: 'yooo where are you', sender: { id: other.id },
        type: 'text', created_at: minutesAgo(58) },
      { id: `${conversationId}_m2`, body: 'park, by the fountain', sender: { id: DevSeed.me.id },
        type: 'text', created_at: minutesAgo(54) },
      { id: `${conversationId}_m3`, body: 'this song is stuck in my head now 😭',
        sender: { id: other.id }, type: 'text', created_at: minutesAgo(4) }
    ];
  }

  private static drop(n: number, user: UserDto, track: number, note: string | undefined,
                      lat: number, lng: number, place: string, likes: number, comments: number,
                      liked: boolean, ago: number): DropDto {
    const t: Track = TRACKS[track];
    const dto: DropDto = {
      id: `dv_drop_${n}`,
      user: user,
      track_name: t.title,
      artist_name: t.artist,
      album_art_url: t.art,
      spotify_track_id: `dv_sp_${n}`,
      latitude: lat,
      longitude: lng,
      location_name: place,
      likes_count: likes,
      comments_count: comments,
      liked_by_me: liked,
      created_at: minutesAgo(ago)
    };
    if (note !== undefined) {
      dto.note = note;
    }
    return dto;
  }

  private static conversation(id: string, other: UserDto, text: string, fromMe: boolean,
                              unread: number, ago: number): ConversationDto {
    return {
      id: id,
      other_user: {
        id: other.id,
        username: other.username,
        display_name: other.display_name,
        avatar_url: other.avatar_url,
        is_friend: other.friend_status === 'friends'
      },
      last_message: {
        id: `${id}_last`,
        body: text,
        sender: { id: fromMe ? DevSeed.me.id : other.id },
        type: 'text',
        created_at: minutesAgo(ago)
      },
      unread_count: unread
    };
  }
}
