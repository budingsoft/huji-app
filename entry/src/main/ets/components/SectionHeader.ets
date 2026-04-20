import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';

@Component
export struct SectionHeader {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop actionText: string = '';
  onAction: () => void = () => {};

  build() {
    Row() {
      Column() {
        Text(this.title)
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        if (this.subtitle) {
          Text(this.subtitle)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: 2 });
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      if (this.actionText) {
        Text(this.actionText + ' ›')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .onClick(() => this.onAction());
      }
    }
    .width('100%')
    .padding({ top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_M });
  }
}
