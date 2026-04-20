import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { KnowledgeData } from '../service/KnowledgeData';
import { KnowledgeItem } from '../model/Knowledge';
import { HuJiNavBar } from '../components/HuJiNavBar';

@Entry
@Component
struct KnowledgePage {
  @State item: KnowledgeItem | null = null;

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    const id = params?.id;
    const list = KnowledgeData.knowledge();
    this.item = list.find(k => k.id === id) ?? list[0];
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '养壶知识' });

      Scroll() {
        Column() {
          if (this.item) {
            // 类目标签
            Row() {
              Text(this.item.tag || this.item.category)
                .fontSize(11)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .borderRadius(10)
                .backgroundColor('#33B8743D');
            }
            .width('100%')
            .padding({ left: HuJiSize.SPACE_XL, top: HuJiSize.SPACE_L });

            Text(this.item.title)
              .fontSize(HuJiSize.FONT_TITLE_L)
              .fontWeight(HuJiFont.WEIGHT_BOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL, top: HuJiSize.SPACE_M })
              .lineHeight(38);

            Text(this.item.summary)
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontColor(HuJiColor.TEXT_SECONDARY)
              .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL, top: HuJiSize.SPACE_M })
              .lineHeight(26);

            Divider()
              .color(HuJiColor.DIVIDER)
              .margin({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL, top: HuJiSize.SPACE_L });

            Text(this.item.content)
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL, top: HuJiSize.SPACE_L })
              .lineHeight(28);
          }

          Row().height(80);
        }
        .width('100%');
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off);
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }
}
