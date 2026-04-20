import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { KnowledgeData } from '../service/KnowledgeData';
import { ShapeItem } from '../model/Knowledge';
import { HuJiNavBar } from '../components/HuJiNavBar';

@Entry
@Component
struct ShapeWikiPage {
  @State shapes: ShapeItem[] = KnowledgeData.shapes();
  @State selectedIdx: number = -1;

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '器型百科' });

      Scroll() {
        Column() {
          // 顶部说明
          Column() {
            Text('十二经典器型')
              .fontSize(HuJiSize.FONT_TITLE_M)
              .fontWeight(HuJiFont.WEIGHT_BOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY);
            Text('从西施到汉瓦,每一种都是一段历史')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .margin({ top: 6 });
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(HuJiSize.SPACE_XL);

          ForEach(this.shapes, (shape: ShapeItem, idx: number) => {
            this.ShapeCard(shape, idx);
          }, (item: ShapeItem) => item.name);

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

  @Builder
  ShapeCard(shape: ShapeItem, idx: number) {
    Column() {
      Row() {
        // 左侧大字符
        Column() {
          Text(shape.name.charAt(0))
            .fontSize(48)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.BRAND_ACCENT);
        }
        .width(80)
        .height(80)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .borderRadius(HuJiSize.RADIUS_M)
        .linearGradient({
          angle: 135,
          colors: [['#5C3220', 0], ['#1A0E08', 1]]
        });

        // 右侧信息
        Column() {
          Row() {
            Text(shape.name)
              .fontSize(HuJiSize.FONT_TITLE_S)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY);
            if (shape.alias) {
              Text(`· ${shape.alias}`)
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .margin({ left: 6 });
            }
          }
          Text(shape.era)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .margin({ top: 4 });
          Text(shape.desc)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .maxLines(this.selectedIdx === idx ? 5 : 2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(20)
            .margin({ top: 6 });
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: HuJiSize.SPACE_L });
      }
      .alignItems(VerticalAlign.Top);

      if (this.selectedIdx === idx) {
        Column() {
          Divider().color(HuJiColor.DIVIDER).margin({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });
          Row() {
            Text('特征')
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .width(40);
            Text(shape.feature)
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .layoutWeight(1);
          }
          .padding({ top: 4, bottom: 4 });
          Row() {
            Text('宜泡')
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .width(40);
            Text(shape.pairTea)
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .layoutWeight(1);
          }
          .padding({ top: 4, bottom: 4 });
        }
        .width('100%');
      }
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ bottom: HuJiSize.SPACE_M })
    .alignSelf(ItemAlign.Center)
    .onClick(() => {
      this.selectedIdx = this.selectedIdx === idx ? -1 : idx;
    });
  }
}
