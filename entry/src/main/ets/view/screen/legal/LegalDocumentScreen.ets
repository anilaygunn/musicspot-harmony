import { i18n } from '@kit.LocalizationKit';
import { util } from '@kit.ArkTS';
import { AppEnv } from '../../../core/util/AppEnv';
import { Logger } from '../../../core/util/Logger';
import { Strings } from '../../../core/util/Strings';
import { BSColor, BSText } from '../../theme/Theme';

/** One block of a section: a paragraph, a subheading, or a bullet list. */
interface LegalBlock {
  type: string;
  text?: string;
  items?: string[];
}

interface LegalSection {
  number?: string;
  title: string;
  content: LegalBlock[];
}

interface LegalDocument {
  category: string;
  title: string;
  lastUpdated: string;
  intro?: string;
  sections: LegalSection[];
}

/** Both languages travel in one file, so there is nothing to pick at build time. */
interface LegalBundle {
  en: LegalDocument;
  tr: LegalDocument;
}

export enum LegalDoc {
  Privacy = 'legal/privacy.json',
  Terms = 'legal/terms.json'
}

/**
 * The privacy policy and the terms of service.
 *
 * The text is not in string.json: it is nearly a hundred paragraphs per
 * document, which belongs in a rawfile rather than the string table. Both
 * files were generated from the iOS sources, with the Turkish pulled from
 * tr.lproj, and carry both languages.
 */
@ComponentV2
export struct LegalDocumentScreen {
  @Require @Param document: LegalDoc;
  @Event onBack: () => void = () => {
  };

  @Local doc: LegalDocument | null = null;

  aboutToAppear(): void {
    this.doc = LegalDocumentScreen.load(this.document);
  }

  private static load(path: LegalDoc): LegalDocument | null {
    try {
      const bytes: Uint8Array = AppEnv.context.resourceManager.getRawFileContentSync(path as string);
      const text: string = util.TextDecoder.create('utf-8').decodeToString(bytes);
      const bundle: LegalBundle = JSON.parse(text) as LegalBundle;
      return i18n.System.getSystemLanguage().startsWith('tr') ? bundle.tr : bundle.en;
    } catch (err) {
      Logger.error(`could not read ${path}: ${err}`);
      return null;
    }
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
        Text(this.doc?.title ?? '')
          .fontSize(BSText.headline.size)
          .fontWeight(BSText.headline.weight)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
      }
      .width('100%')
      .padding({ left: 12, right: 16, top: 8, bottom: 8 })

      if (this.doc !== null) {
        Scroll() {
          Column() {
            Column({ space: 6 }) {
              Text(this.doc!.category)
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(BSColor.textSecondary)
                .letterSpacing(1.5)
                .textCase(TextCase.UpperCase)
                .width('100%')
                .textAlign(TextAlign.Start)
              Text(this.doc!.title)
                .fontSize(28)
                .fontWeight(FontWeight.Bold)
                .fontColor(BSColor.textPrimary)
                .width('100%')
                .textAlign(TextAlign.Start)
              Text(Strings.format($r('app.string.legal_last_updated'), this.doc!.lastUpdated))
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

            if (this.doc!.intro !== undefined) {
              Text(this.doc!.intro)
                .fontSize(15)
                .fontColor(BSColor.textSecondary)
                .width('100%')
                .textAlign(TextAlign.Start)
                .padding({ left: 20, right: 20, top: 20, bottom: 20 })
              Divider()
                .strokeWidth(1)
                .color(BSColor.hairline)
            }

            ForEach(this.doc!.sections, (section: LegalSection) => {
              Column() {
                this.section(section)
                Divider()
                  .strokeWidth(1)
                  .color(BSColor.hairline)
              }
            }, (section: LegalSection) => section.title)
          }
          .width('100%')
        }
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
  }

  @Builder
  section(section: LegalSection) {
    Column({ space: 12 }) {
      Row({ space: 10 }) {
        if (section.number !== undefined) {
          Text(section.number)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontFamily('monospace')
            .fontColor(BSColor.textSecondary)
            .width(24)
            .textAlign(TextAlign.Start)
        }
        Text(section.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(BSColor.textPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      ForEach(section.content, (block: LegalBlock, index: number) => {
        this.block(block)
      }, (block: LegalBlock, index: number) => `${section.title}_${index}`)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 20, bottom: 20 })
  }

  @Builder
  block(block: LegalBlock) {
    if (block.type === 'subheading') {
      Text(block.text)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(BSColor.textPrimary)
        .width('100%')
        .textAlign(TextAlign.Start)
        .margin({ top: 4 })
    } else if (block.type === 'bullets') {
      Column({ space: 7 }) {
        ForEach(block.items ?? [], (item: string) => {
          Row({ space: 10 }) {
            Text('·')
              .fontSize(16)
              .fontColor(BSColor.textSecondary)
            Text(item)
              .fontSize(14)
              .fontColor(BSColor.textSecondary)
              .layoutWeight(1)
              .textAlign(TextAlign.Start)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        }, (item: string) => item)
      }
      .width('100%')
    } else {
      Text(block.text)
        .fontSize(14)
        .fontColor(BSColor.textSecondary)
        .width('100%')
        .textAlign(TextAlign.Start)
    }
  }
}
