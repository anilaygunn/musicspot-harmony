import { http } from '@kit.NetworkKit';
import { Endpoints } from '../core/net/Endpoints';
import { IHttpClient } from '../core/net/HttpClient';
import { Json } from '../core/net/Json';
import { ConversationDto, Envelope, MessageDto } from '../model/Dto';
import { Conversation, Message, MessagesPage } from '../model/Message';

/** The page size the backend serves; used to guess hasMore when meta is absent. */
const PAGE_SIZE: number = 50;

interface StartConversationBody {
  user_id: string;
}

/**
 * REST half of messaging — the live half is WebSocketService.
 * History is paged backwards with before_id, not a page number.
 */
export class ConversationRepository {
  private api: IHttpClient;

  constructor(api: IHttpClient) {
    this.api = api;
  }

  async conversations(): Promise<Conversation[]> {
    const raw: string = await this.api.send(Endpoints.CONVERSATIONS, http.RequestMethod.GET);
    return Conversation.fromDtoList(Json.unwrap<ConversationDto[]>(raw));
  }

  async messages(conversationId: string, beforeId?: string): Promise<MessagesPage> {
    const raw: string = await this.api.send(Endpoints.messages(conversationId, beforeId),
      http.RequestMethod.GET);
    const envelope: Envelope<MessageDto[]> = Json.envelope<MessageDto[]>(raw);
    const messages: Message[] = Message.fromDtoList(envelope.data);
    const result: MessagesPage = {
      messages: messages,
      hasMore: envelope.meta?.has_more ?? (messages.length >= PAGE_SIZE)
    };
    return result;
  }

  /** Returns the existing conversation if one already exists. */
  async startConversation(userId: string): Promise<Conversation> {
    const body: StartConversationBody = { user_id: userId };
    const raw: string = await this.api.send(Endpoints.START_CONVERSATION, http.RequestMethod.POST, body);
    return Conversation.fromDto(Json.unwrap<ConversationDto>(raw));
  }
}
