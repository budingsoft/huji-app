import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { KnowledgeData } from '../service/KnowledgeData';
import { ClayItem } from '../model/Knowledge';
import { HuJiNavBar } from '../components/HuJiNavBar';

@Entry
@Component
struct ClayWikiPage {
  @State clays: ClayItem[] = KnowledgeData.clays();

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '泥料百科' });

      Scroll() {
        Column() {
          Column() {
            Text('紫砂十泥')
              .fontSize(HuJiSize.FONT_TITLE_M)
              .fontWeight(HuJiFont.WEIGHT_BOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY);
            Text('每一种泥,都是大地的礼物')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .margin({ top: 6 });
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(HuJiSize.SPACE_XL);

          ForEach(this.clays, (clay: ClayItem) => {
            this.ClayCard(clay);
          }, (item: ClayItem) => item.name);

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
  ClayCard(clay: ClayItem) {
    Column() {
      // 顶部色块
      Column() {
        Row() {
          Text(clay.name)
            .fontSize(HuJiSize.FONT_TITLE_S)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .layoutWeight(1);
          Text(clay.color)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.BRAND_ACCENT);
        }
        .width('100%');

        Text(clay.origin)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 4 });
      }
      .width('100%')
      .padding(HuJiSize.SPACE_L)
      .linearGradient({
        angle: 135,
        colors: this.clayGradient(clay.name)
      })
      .borderRadius({ topLeft: HuJiSize.RADIUS_L, topRight: HuJiSize.RADIUS_L })
      .alignItems(HorizontalAlign.Start);

      // 详情
      Column() {
        Text(clay.desc)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .lineHeight(22);

        Row() {
          Text('质感')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .width(40);
          Text(clay.texture)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .layoutWeight(1);
        }
        .margin({ top: HuJiSize.SPACE_M });

        Row() {
          Text('宜泡')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .width(40);
          Text(clay.pairTea)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .layoutWeight(1);
        }
        .margin({ top: 6 });
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius({ bottomLeft: HuJiSize.RADIUS_L, bottomRight: HuJiSize.RADIUS_L });
    }
    .width('92%')
    .clip(true)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ bottom: HuJiSize.SPACE_M })
    .alignSelf(ItemAlign.Center);
  }

  private clayGradient(name: string): Array<[ResourceColor, number]> {
    if (name.indexOf('朱') >= 0 || name.indexOf('红') >= 0) {
      return [['#7A2A1E', 0], ['#3A140C', 1]];
    }
    if (name.indexOf('段') >= 0 || name.indexOf('黄') >= 0) {
      return [['#8C6531', 0], ['#3A2814', 1]];
    }
    if (name.indexOf('绿') >= 0) {
      return [['#3F4E2F', 0], ['#1A2010', 1]];
    }
    if (name.indexOf('降坡') >= 0) {
      return [['#7A4A28', 0], ['#2C1810', 1]];
    }
    return [['#5C3220', 0], ['#1A0E08', 1]];
  }
}
