import { BSColor, BSRadius, BSText } from '../theme/Theme';

/** Filled search box with a leading magnifier — artists, tracks, people. */
@ComponentV2
export struct SearchField {
  @Param placeholder: ResourceStr = '';
  @Param text: string = '';
  @Event onTextChange: (value: string) => void = () => {
  };

  @Local value: string = '';

  aboutToAppear(): void {
    this.value = this.text;
  }

  /** clearSearch() empties the query in the ViewModel; follow it. */
  @Monitor('text')
  onParamChange(): void {
    if (this.value !== this.text) {
      this.value = this.text;
    }
  }

  build() {
    Row({ space: 10 }) {
      SymbolGlyph($r('sys.symbol.magnifyingglass'))
        .fontSize(15)
        .fontColor([BSColor.textTertiary])
      TextInput({ text: $$this.value, placeholder: this.placeholder })
        .fontSize(BSText.body.size)
        .fontColor(BSColor.textPrimary)
        .placeholderColor(BSColor.textTertiary)
        .backgroundColor(Color.Transparent)
        .borderRadius(0)
        .padding(0)
        .layoutWeight(1)
        .onChange((value: string) => this.onTextChange(value))
    }
    .width('100%')
    .height(48)
    .padding({ left: 16, right: 16 })
    .backgroundColor(BSColor.surface)
    .borderRadius(BSRadius.SM)
  }
}
