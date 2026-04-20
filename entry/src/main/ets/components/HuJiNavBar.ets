import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { router } from '@kit.ArkUI';

@Component
export struct HuJiNavBar {
  @Prop title: string = '';
  @Prop showBack: boolean = true;
  @Prop rightText: string = '';
  onRight: () => void = () => {};

  build() {
    Row() {
      // 左侧返回
      if (this.showBack) {
        Row() {
          Text('‹')
            .fontSize(36)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .fontWeight(HuJiFont.WEIGHT_REGULAR);
        }
        .width(48)
        .height(HuJiSize.NAV_BAR_HEIGHT)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          router.back();
        });
      } else {
        Blank().width(48);
      }

      // 标题
      Text(this.title)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis });

      // 右侧
      if (this.rightText) {
        Row() {
          Text(this.rightText)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.BRAND_ACCENT);
        }
        .width(64)
        .height(HuJiSize.NAV_BAR_HEIGHT)
        .justifyContent(FlexAlign.Center)
        .onClick(() => this.onRight());
      } else {
        Blank().width(48);
      }
    }
    .width('100%')
    .height(HuJiSize.NAV_BAR_HEIGHT)
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }
}
