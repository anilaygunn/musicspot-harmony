import { DateUtil } from '../../core/util/DateUtil';
import { Conversation, Message } from '../../model/Message';
import { User } from '../../model/User';
import { AsyncImage } from './AsyncImage';
import { BSColor, BSText } from '../theme/Theme';

/** One inbox row: who, when, and a one-line preview. */
@ComponentV2
export struct ConversationRow {
  @Require @Param conversation: Conversation;

  private other(): User | undefined {
    return this.conversation.otherParticipant;
  }

  /** A shared drop has no text of its own, so it gets its own preview line. */
  private preview(): ResourceStr {
    const last: Message | undefined = this.conversation.lastMessage;
    if (last === undefined) {
      return '';
    }
    if (last.drop !== undefined || last.type === 'drop_share') {
      return $r('app.string.msg_shared_drop_emoji');
    }
    return last.text ?? '';
  }

  build() {
    Row({ space: 12 }) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        AsyncImage({ url: this.other()?.profileImageURL, side: 52, corner: 26 })

        if (this.conversation.unreadCount > 0) {
          Stack() {
            Text(`${Math.min(this.conversation.unreadCount, 9)}`)
              .fontSize(BSText.micro.size)
              .fontWeight(BSText.micro.weight)
              .fontColor(BSColor.textInverse)
          }
          .width(16)
          .height(16)
          .backgroundColor(BSColor.accent)
          .borderRadius(8)
          .offset({ x: 2, y: 2 })
        }
      }

      Column({ space: 3 }) {
        Row() {
          Text(this.other()?.displayName ?? '')
            .fontSize(15)
            .fontWeight(this.conversation.unreadCount > 0 ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(BSColor.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
            .textAlign(TextAlign.Start)
          if (this.conversation.lastMessage !== undefined) {
            Text(DateUtil.timeAgo(this.conversation.lastMessage!.createdAt))
              .fontSize(BSText.caption.size)
              .fontWeight(BSText.caption.weight)
              .fontColor(BSColor.textSecondary)
          }
        }
        .width('100%')

        Text(this.preview())
          .fontSize(14)
          .fontColor(this.conversation.unreadCount > 0 ? BSColor.textPrimary : BSColor.textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ top: 12, bottom: 12 })
  }
}
