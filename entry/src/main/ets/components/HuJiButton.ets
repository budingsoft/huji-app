import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';

export enum HuJiButtonType {
  PRIMARY = 'primary',
  SECONDARY = 'secondary',
  GHOST = 'ghost'
}

@Component
export struct HuJiButton {
  @Prop label: string = '';
  @Prop type: HuJiButtonType = HuJiButtonType.PRIMARY;
  @Prop disabled: boolean = false;
  @Prop fullWidth: boolean = true;
  @Prop iconResource: string = '';
  onTap: () => void = () => {};

  build() {
    Row() {
      if (this.iconResource) {
        Text(this.iconResource)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontColor(this.fontColor())
          .margin({ right: HuJiSize.SPACE_S });
      }
      Text(this.label)
        .fontSize(HuJiSize.FONT_BODY_L)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(this.fontColor());
    }
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .width(this.fullWidth ? '100%' : 'auto')
    .height(HuJiSize.BUTTON_HEIGHT)
    .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL })
    .borderRadius(HuJiSize.RADIUS_M)
    .backgroundColor(this.bgColor())
    .border(this.type === HuJiButtonType.GHOST
      ? { width: 1, color: HuJiColor.BRAND_PRIMARY }
      : { width: 0 })
    .opacity(this.disabled ? 0.4 : 1)
    .onClick(() => {
      if (!this.disabled) this.onTap();
    });
  }

  private bgColor(): string {
    switch (this.type) {
      case HuJiButtonType.PRIMARY: return HuJiColor.BRAND_PRIMARY;
      case HuJiButtonType.SECONDARY: return HuJiColor.SURFACE_ELEVATED;
      case HuJiButtonType.GHOST: return '#00000000';
      default: return HuJiColor.BRAND_PRIMARY;
    }
  }

  private fontColor(): string {
    switch (this.type) {
      case HuJiButtonType.PRIMARY: return HuJiColor.TEXT_PRIMARY;
      case HuJiButtonType.SECONDARY: return HuJiColor.TEXT_PRIMARY;
      case HuJiButtonType.GHOST: return HuJiColor.BRAND_PRIMARY;
      default: return HuJiColor.TEXT_PRIMARY;
    }
  }
}
