import { BSColor, BSMetric, BSText } from '../theme/Theme';

@ComponentV2
export struct BSPrimaryButton {
  @Param label: ResourceStr = '';
  @Param loading: boolean = false;
  @Param isEnabled: boolean = true;
  @Event onTap: () => void = () => {
  };

  build() {
    Button({ type: ButtonType.Capsule, stateEffect: true }) {
      if (this.loading) {
        LoadingProgress()
          .width(26)
          .height(26)
          .color(BSColor.textPrimary)
      } else {
        Text(this.label)
          .fontSize(BSText.bodyEmph.size)
          .fontWeight(BSText.bodyEmph.weight)
          .fontColor(BSColor.textPrimary)
      }
    }
    .width('100%')
    .height(BSMetric.BUTTON_HEIGHT)
    .backgroundColor(BSColor.accentSoft)
    .enabled(this.isEnabled && !this.loading)
    .opacity(this.isEnabled ? 1 : 0.5)
    .onClick(() => this.onTap())
  }
}

@ComponentV2
export struct BSSecondaryButton {
  @Param label: ResourceStr = '';
  @Param isEnabled: boolean = true;
  @Param leadingChevron: boolean = false;
  @Event onTap: () => void = () => {
  };

  build() {
    Button({ type: ButtonType.Capsule, stateEffect: true }) {
      Row({ space: 4 }) {
        if (this.leadingChevron) {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor([BSColor.textPrimary])
        }
        Text(this.label)
          .fontSize(BSText.bodyEmph.size)
          .fontWeight(BSText.bodyEmph.weight)
          .fontColor(BSColor.textPrimary)
      }
    }
    .width('100%')
    .height(BSMetric.BUTTON_HEIGHT)
    .backgroundColor(Color.Transparent)
    .borderWidth(1.5)
    .borderColor(BSColor.surfaceHigh)
    .enabled(this.isEnabled)
    .opacity(this.isEnabled ? 1 : 0.5)
    .onClick(() => this.onTap())
  }
}

@ComponentV2
export struct BopPrimaryButton {
  @Param label: ResourceStr = '';
  @Param loading: boolean = false;
  @Param isEnabled: boolean = true;
  @Event onTap: () => void = () => {
  };

  build() {
    Button({ type: ButtonType.Capsule, stateEffect: true }) {
      if (this.loading) {
        LoadingProgress()
          .width(26)
          .height(26)
          .color(BSColor.textInverse)
      } else {
        Text(this.label)
          .fontSize(BSText.bodyEmph.size)
          .fontWeight(BSText.bodyEmph.weight)
          .fontColor(BSColor.textInverse)
      }
    }
    .width('100%')
    .height(BSMetric.BUTTON_HEIGHT)
    .backgroundColor(BSColor.accent)
    .enabled(this.isEnabled && !this.loading)
    .opacity(this.isEnabled ? 1 : 0.5)
    .onClick(() => this.onTap())
  }
}
