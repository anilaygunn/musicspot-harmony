import { BSColor, BSText } from '../theme/Theme';

/**
 * Underlined single-line field.
 *
 * Why the @Local mirror: the ViewModel rewrites some fields as you type
 * (sanitizeUsername lowercases and strips characters, continueWithEmail trims).
 * `$$` gives the built-in TextInput a genuine two-way binding to a component
 * state, and @Monitor pushes a ViewModel-side rewrite back into it — without
 * that, the box would keep showing what was typed while the ViewModel held
 * something else.
 */
@ComponentV2
export struct BopTextField {
  @Param placeholder: ResourceStr = '';
  @Param text: string = '';
  /** Onboarding's fields are roomier than the profile sheet's. */
  @Param verticalPadding: number = 4;
  @Event onTextChange: (value: string) => void = () => {
  };

  @Local value: string = '';

  aboutToAppear(): void {
    this.value = this.text;
  }

  @Monitor('text')
  onParamChange(): void {
    if (this.value !== this.text) {
      this.value = this.text;
    }
  }

  build() {
    Column({ space: 6 }) {
      TextInput({ text: $$this.value, placeholder: this.placeholder })
        .fontSize(BSText.body.size)
        .fontWeight(BSText.body.weight)
        .fontColor(BSColor.textPrimary)
        .placeholderColor(BSColor.textTertiary)
        .backgroundColor(Color.Transparent)
        .borderRadius(0)
        .enableKeyboardOnFocus(false)
        .padding({ left: 4, right: 4, top: this.verticalPadding, bottom: this.verticalPadding })
        .onChange((value: string) => this.onTextChange(value))
      Divider()
        .strokeWidth(1)
        .color(BSColor.hairline)
    }
    .width('100%')
  }
}

/** Underlined multi-line field with a live character counter (bio, note). */
@ComponentV2
export struct BopTextEditor {
  @Param placeholder: ResourceStr = '';
  @Param text: string = '';
  @Param maxLength: number = 150;
  @Param minHeight: number = 60;
  /** Onboarding puts the counter on the hairline instead of under it. */
  @Param counterInline: boolean = false;
  @Event onTextChange: (value: string) => void = () => {
  };

  @Local value: string = '';

  aboutToAppear(): void {
    this.value = this.text;
  }

  @Monitor('text')
  onParamChange(): void {
    if (this.value !== this.text) {
      this.value = this.text;
    }
  }

  build() {
    Column({ space: 4 }) {
      TextArea({ text: $$this.value, placeholder: this.placeholder })
        .fontSize(BSText.body.size)
        .fontWeight(BSText.body.weight)
        .fontColor(BSColor.textPrimary)
        .placeholderColor(BSColor.textTertiary)
        .backgroundColor(Color.Transparent)
        .borderRadius(0)
        .padding({ left: 4, right: 4, top: 8, bottom: 8 })
        .constraintSize({ minHeight: this.minHeight, maxHeight: 120 })
        .maxLength(this.maxLength)
        .onChange((value: string) => this.onTextChange(value))

      if (this.counterInline) {
        Row({ space: 8 }) {
          Divider()
            .strokeWidth(1)
            .color(BSColor.hairline)
            .layoutWeight(1)
          Text(`${this.value.length}/${this.maxLength}`)
            .fontSize(BSText.micro.size)
            .fontWeight(BSText.micro.weight)
            .fontColor(BSColor.textTertiary)
        }
        .width('100%')
      } else {
        Divider()
          .strokeWidth(1)
          .color(BSColor.hairline)
        Text(`${this.value.length}/${this.maxLength}`)
          .fontSize(BSText.micro.size)
          .fontWeight(BSText.micro.weight)
          .fontColor(BSColor.textTertiary)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.End)
  }
}
