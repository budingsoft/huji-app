import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';

@Component
export struct EmptyState {
  @Prop title: string = '空空如也';
  @Prop subtitle: string = '';
  @Prop actionText: string = '';
  onAction: () => void = () => {};

  build() {
    Column() {
      Text('〇')
        .fontSize(72)
        .fontColor(HuJiColor.BRAND_PRIMARY)
        .opacity(0.3)
        .margin({ bottom: HuJiSize.SPACE_XXL });

      Text(this.title)
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .margin({ bottom: HuJiSize.SPACE_S });

      if (this.subtitle) {
        Text(this.subtitle)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .textAlign(TextAlign.Center)
          .margin({ bottom: HuJiSize.SPACE_XXL });
      }

      if (this.actionText) {
        Row() {
          Text(this.actionText)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.BRAND_ACCENT);
        }
        .padding({
          left: HuJiSize.SPACE_XL,
          right: HuJiSize.SPACE_XL,
          top: HuJiSize.SPACE_M,
          bottom: HuJiSize.SPACE_M
        })
        .borderRadius(HuJiSize.RADIUS_XXL)
        .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
        .onClick(() => this.onAction());
      }
    }
    .width('100%')
    .padding({ top: HuJiSize.SPACE_HUGE, bottom: HuJiSize.SPACE_HUGE })
    .alignItems(HorizontalAlign.Center);
  }
}
