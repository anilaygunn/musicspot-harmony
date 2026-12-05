import { MessageDto, ConversationDto, OtherUserDto, DropMetadataDto } from './Dto';
import { User } from './User';
import { Drop } from './Drop';
import { DateUtil } from '../core/util/DateUtil';

export interface MessageInit {
  id: string;
  conversationId?: string;
  senderId: string;
  text?: string;
  type?: string;
  drop?: Drop;
  createdAt: number;
}

export class Message {
  id: string;
  conversationId: string;
  senderId: string;
  /** "text" or "drop_share" */
  type: string;
  text?: string;
  drop?: Drop;
  createdAt: number;

  constructor(init: MessageInit) {
    this.id = init.id;
    this.conversationId = init.conversationId ?? '';
    this.senderId = init.senderId;
    this.text = init.text;
    this.type = init.type ?? 'text';
    this.drop = init.drop;
    this.createdAt = init.createdAt;
  }

  static fromDto(dto: MessageDto): Message {
    const type: string = dto.type ?? 'text';
    // REST sends a nested sender object; the WS new_message frame sends sender_id.
    const senderId: string = dto.sender !== undefined ? dto.sender.id : (dto.sender_id ?? '');
    const createdAt: number = DateUtil.parseIso(dto.created_at);

    let drop: Drop | undefined = undefined;
    const meta: DropMetadataDto | undefined = dto.metadata;
    if (type === 'drop_share' && meta !== undefined) {
      drop = new Drop({
        id: meta.drop_id ?? dto.id,
        user: new User({ id: senderId }),
        trackName: meta.track_name ?? '',
        artistName: meta.artist_name ?? '',
        albumArtUrl: meta.album_art_url,
        latitude: 0,
        longitude: 0,
        createdAt: createdAt
      });
    }

    return new Message({
      id: dto.id,
      conversationId: dto.conversation_id ?? '',
      senderId: senderId,
      text: dto.body,
      type: type,
      drop: drop,
      createdAt: createdAt
    });
  }

  static fromDtoList(list: MessageDto[]): Message[] {
    return list.map((dto: MessageDto) => Message.fromDto(dto));
  }

  get isLocalEcho(): boolean {
    return this.id.startsWith('local_');
  }
}

export class Conversation {
  id: string;
  participants: User[];
  lastMessage?: Message;
  unreadCount: number;
  /** false → the other user is not a friend yet, so this is a message request. */
  isFriend: boolean;

  constructor(id: string, participants: User[], lastMessage: Message | undefined,
              unreadCount: number, isFriend: boolean = true) {
    this.id = id;
    this.participants = participants;
    this.lastMessage = lastMessage;
    this.unreadCount = unreadCount;
    this.isFriend = isFriend;
  }

  get otherParticipant(): User | undefined {
    return this.participants.length > 0 ? this.participants[0] : undefined;
  }

  static fromDto(dto: ConversationDto): Conversation {
    let participants: User[] = [];
    let isFriend: boolean = true;

    // Conversations list: other_user carries is_friend.
    // Start conversation: participants array (always a friend or self-initiated).
    const other: OtherUserDto | undefined = dto.other_user;
    if (other !== undefined) {
      participants = [new User({
        id: other.id,
        displayName: other.display_name ?? '',
        username: other.username ?? '',
        profileImageURL: other.avatar_url
      })];
      isFriend = other.is_friend ?? true;
    } else if (dto.participants !== undefined) {
      participants = User.fromDtoList(dto.participants);
    }

    const last: Message | undefined = dto.last_message !== undefined
      ? Message.fromDto(dto.last_message)
      : undefined;

    return new Conversation(dto.id, participants, last, dto.unread_count ?? 0, isFriend);
  }

  static fromDtoList(list: ConversationDto[]): Conversation[] {
    return list.map((dto: ConversationDto) => Conversation.fromDto(dto));
  }
}

export interface MessagesPage {
  messages: Message[];
  hasMore: boolean;
}
