import { Di } from '../../di/Container';
import { ApiError } from '../../core/net/ApiError';
import { ReportReason, ReportReasons, ReportTargetType } from '../../repository/ReportRepository';
import { BSPrimaryButton } from '../component/BSButton';
import { BopTextEditor } from '../component/BopTextField';
import { BSColor, BSRadius, BSText } from '../theme/Theme';

const NOTE_MAX: number = 500;

/** Reporting a drop, a comment or a message. Same sheet for all three. */
@ComponentV2
export struct ReportSheet {
  @Require @Param targetType: ReportTargetType;
  @Require @Param targetId: string;
  @Event onClose: () => void = () => {
  };

  @Local reason: ReportReason = ReportReason.Spam;
  @Local note: string = '';
  @Local sending: boolean = false;
  @Local submitted: boolean = false;
  @Local errorMessage: string | null = null;

  private async submit(): Promise<void> {
    if (this.sending) {
      return;
    }
    this.sending = true;
    this.errorMessage = null;
    try {
      await Di.get().reports.report(this.targetType, this.targetId, this.reason,
        this.note.length === 0 ? undefined : this.note);
      this.submitted = true;
    } catch (err) {
      this.errorMessage = ApiError.describe(err);
    }
    this.sending = false;
  }

  build() {
    Column({ space: 16 }) {
      if (this.submitted) {
        // Confirmation replaces the form; there is nothing left to do here.
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
            .fontSize(48)
            .fontColor([BSColor.success])
          Text($r('app.string.report_submitted_title'))
            .fontSize(BSText.title3.size)
            .fontWeight(BSText.title3.weight)
            .fontFamily(BSText.title3.family)
            .fontColor(BSColor.textPrimary)
          Text($r('app.string.report_submitted_body'))
            .fontSize(BSText.subhead.size)
            .fontWeight(BSText.subhead.weight)
            .fontColor(BSColor.textSecondary)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .padding({ top: 24, bottom: 24 })

        BSPrimaryButton({
          label: $r('app.string.common_close'),
          onTap: () => this.onClose()
        })
      } else {
        Text($r('app.string.report_title'))
          .fontSize(BSText.title3.size)
          .fontWeight(BSText.title3.weight)
          .fontFamily(BSText.title3.family)
          .fontColor(BSColor.textPrimary)
          .width('100%')
          .textAlign(TextAlign.Start)

        Text($r('app.string.report_reason_title'))
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Start)

        Column({ space: 8 }) {
          ForEach(ReportReasons.ALL, (option: ReportReason) => {
            Row() {
              Text(ReportReasons.displayName(option))
                .fontSize(BSText.body.size)
                .fontWeight(BSText.body.weight)
                .fontColor(BSColor.textPrimary)
                .layoutWeight(1)
                .textAlign(TextAlign.Start)
              if (this.reason === option) {
                SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
                  .fontSize(20)
                  .fontColor([BSColor.accent])
              }
            }
            .width('100%')
            .padding(14)
            .backgroundColor(this.reason === option ? BSColor.accentSoft : BSColor.surface)
            .borderRadius(BSRadius.SM)
            .onClick(() => {
              this.reason = option;
            })
          }, (option: ReportReason) => option as string)
        }
        .width('100%')

        Text($r('app.string.report_note_section'))
          .fontSize(BSText.caption.size)
          .fontWeight(BSText.caption.weight)
          .fontColor(BSColor.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Start)

        BopTextEditor({
          placeholder: $r('app.string.report_note_placeholder'),
          text: this.note,
          maxLength: NOTE_MAX,
          onTextChange: (value: string) => {
            this.note = value;
          }
        })

        if (this.errorMessage !== null) {
          Text(this.errorMessage)
            .fontSize(BSText.caption.size)
            .fontWeight(BSText.caption.weight)
            .fontColor(BSColor.danger)
            .width('100%')
            .textAlign(TextAlign.Start)
        }

        BSPrimaryButton({
          label: $r('app.string.report_submit'),
          loading: this.sending,
          onTap: () => {
            this.submit();
          }
        })
      }
    }
    .width('100%')
    .padding(24)
    .backgroundColor(BSColor.bgPrimary)
  }
}
