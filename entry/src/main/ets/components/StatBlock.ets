import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';

@Component
export struct StatBlock {
  @Prop value: string = '0';
  @Prop unit: string = '';
  @Prop label: string = '';
  @Prop accent: boolean = false;

  build() {
    Column() {
      Row() {
        Text(this.value)
          .fontSize(HuJiSize.FONT_TITLE_L)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(this.accent ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_PRIMARY);
        if (this.unit) {
          Text(this.unit)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ left: 2, bottom: 4 });
        }
      }
      .alignItems(VerticalAlign.Bottom);

      Text(this.label)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ top: 4 });
    }
    .alignItems(HorizontalAlign.Center);
  }
}
