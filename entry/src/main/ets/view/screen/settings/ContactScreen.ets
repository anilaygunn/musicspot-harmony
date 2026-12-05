import { BusinessError } from '@kit.BasicServicesKit';
import { AppEnv } from '../../../core/util/AppEnv';
import { Logger } from '../../../core/util/Logger';
import { BSColor, BSText } from '../../theme/Theme';

/** Four inboxes, so a message reaches the right person. */
@ComponentV2
export struct ContactScreen {
  @Event onBack: () => void = () => {
  };

  private mail(address: string): void {
    AppEnv.context.openLink(`mailto:${address}`).catch((error: BusinessError) => {
      Logger.warn(`no mail handler (${error.code})`);
    });
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor([BSColor.textPrimary])
          .width(32)
          .height(32)
          .onClick(() => this.onBack())
        Text($r('app.string.contact_title'))
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
      }
      .width('100%')
      .padding({ left: 12, right: 16, top: 8, bottom: 8 })

      Scroll() {
        Column() {
          Column({ space: 6 }) {
            Text($r('app.string.contact_title'))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.textSecondary)
              .letterSpacing(1.5)
              .textCase(TextCase.UpperCase)
              .width('100%')
              .textAlign(TextAlign.Start)
            Text($r('app.string.contact_header'))
              .fontSize(28)
              .fontWeight(FontWeight.Bold)
              .fontColor(BSColor.textPrimary)
              .width('100%')
              .textAlign(TextAlign.Start)
            Text($r('app.string.contact_subtitle'))
              .fontSize(BSText.subhead.size)
              .fontWeight(BSText.subhead.weight)
              .fontColor(BSColor.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Start)
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 24, bottom: 20 })

          Divider()
            .strokeWidth(1)
            .color(BSColor.hairline)

          this.row($r('sys.symbol.wrench_and_screwdriver'), $r('app.string.contact_support'),
            $r('app.string.contact_support_desc'), 'support@bopspot.app')
          Divider()
            .strokeWidth(1)
            .color(BSColor.hairline)
            .padding({ left: 20 })
          this.row($r('sys.symbol.lock'), $r('app.string.contact_privacy'),
            $r('app.string.contact_privacy_desc'), 'privacy@bopspot.app')
          Divider()
            .strokeWidth(1)
            .color(BSColor.hairline)
            .padding({ left: 20 })
          this.row($r('sys.symbol.doc_text'), $r('app.string.contact_legal'),
            $r('app.string.contact_legal_desc'), 'legal@bopspot.app')
          Divider()
            .strokeWidth(1)
            .color(BSColor.hairline)
            .padding({ left: 20 })
          this.row($r('sys.symbol.ellipsis_message'), $r('app.string.contact_general'),
            $r('app.string.contact_general_desc'), 'hello@bopspot.app')

          Text($r('app.string.contact_response_note'))
            .fontSize(13)
            .fontColor(BSColor.textSecondary)
            .width('100%')
            .textAlign(TextAlign.Start)
            .padding({ left: 20, right: 20, top: 24, bottom: 24 })
        }
        .width('100%')
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }

  @Builder
  row(icon: Resource, title: ResourceStr, description: ResourceStr, address: string) {
    Row({ space: 16 }) {
      SymbolGlyph(icon)
        .fontSize(18)
        .fontColor([BSColor.textPrimary])
        .width(28)
        .height(28)
        .margin({ top: 2 })
      Column({ space: 4 }) {
        Text(title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(description)
          .fontSize(13)
          .fontColor(BSColor.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Start)
        Text(address)
          .fontSize(13)
          .fontColor(BSColor.textPrimary)
          .decoration({ type: TextDecorationType.Underline })
          .width('100%')
          .textAlign(TextAlign.Start)
          .margin({ top: 2 })
          .onClick(() => {
            this.mail(address);
          })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ left: 20, right: 20, top: 18, bottom: 18 })
  }
}
