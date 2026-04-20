import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';
import { KnowledgeData } from '../service/KnowledgeData';
import { KnowledgeItem } from '../model/Knowledge';
import { SectionHeader } from '../components/SectionHeader';

@Component
export struct DiscoverPage {
  @State knowledge: KnowledgeItem[] = KnowledgeData.knowledge();

  build() {
    Column() {
      Row().height(44);

      // 标题
      Row() {
        Text('发现')
          .fontSize(HuJiSize.FONT_TITLE_L)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .layoutWeight(1);
      }
      .width('100%')
      .padding({
        left: HuJiSize.SPACE_XL,
        right: HuJiSize.SPACE_XL,
        top: HuJiSize.SPACE_L
      });

      Scroll() {
        Column() {
          // Hero 卡片
          this.HeroBanner();

          // 入口宫格
          this.EntryGrid();

          // 知识列表
          Column() {
            Row() {
              SectionHeader({
                title: '养壶知识',
                subtitle: '少走弯路,从这里开始'
              });
            }
            .width('100%')
            .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL });

            ForEach(this.knowledge, (item: KnowledgeItem) => {
              this.KnowledgeRow(item);
            }, (item: KnowledgeItem) => item.id);
          }

          Row().height(120);
        }
        .width('100%');
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring);
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }

  @Builder
  HeroBanner() {
    Stack({ alignContent: Alignment.BottomStart }) {
      Column()
        .width('100%')
        .height(160)
        .borderRadius(HuJiSize.RADIUS_XL)
        .linearGradient({
          angle: 135,
          colors: [['#5C3220', 0], ['#1A0E08', 1]]
        });

      // 装饰
      Circle({ width: 200, height: 200 })
        .fill('#00000000')
        .stroke(HuJiColor.BRAND_PRIMARY)
        .strokeWidth(0.6)
        .opacity(0.3)
        .position({ x: '70%', y: '20%' });

      Column() {
        Text('紫砂之道')
          .fontSize(HuJiSize.FONT_TITLE_M)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text('从开壶到包浆,陪你慢慢走')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .padding(HuJiSize.SPACE_XL);
    }
    .width('92%')
    .height(160)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  EntryGrid() {
    Column() {
      // 重点入口:工艺师查询(占整行)
      Row() {
        Column() {
          Row() {
            Text('🛡')
              .fontSize(20)
              .fontColor(HuJiColor.BRAND_ACCENT);
            Text('  工艺师职称查询')
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY);
            Text('  HOT')
              .fontSize(9)
              .fontColor(HuJiColor.TEXT_INVERSE)
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
              .borderRadius(4)
              .backgroundColor(HuJiColor.BRAND_ACCENT)
              .margin({ left: 6 });
          };
          Text('辨真伪 · 查履历 · 避虚衔')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: 6 });
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1);
        Text('›')
          .fontSize(24)
          .fontColor(HuJiColor.BRAND_ACCENT);
      }
      .width('100%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor('#33B8743D')
      .borderRadius(HuJiSize.RADIUS_L)
      .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
      .margin({ bottom: HuJiSize.SPACE_M })
      .onClick(() => {
        router.pushUrl({ url: 'pages/CraftsmanWikiPage' });
      });

      // AI 识壶入口
      Row() {
        Column() {
          Row() {
            Text('⬡')
              .fontSize(20)
              .fontColor(HuJiColor.BRAND_ACCENT);
            Text('  AI 智能识壶')
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY);
            Text('  NEW')
              .fontSize(9)
              .fontColor(HuJiColor.TEXT_INVERSE)
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
              .borderRadius(4)
              .backgroundColor(HuJiColor.SUCCESS)
              .margin({ left: 6 });
          };
          Text('拍照识别器型 · 泥料 · 估价')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: 6 });
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1);
        Text('›')
          .fontSize(24)
          .fontColor(HuJiColor.BRAND_ACCENT);
      }
      .width('100%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L)
      .border({ width: 1, color: HuJiColor.DIVIDER })
      .margin({ bottom: HuJiSize.SPACE_M })
      .onClick(() => {
        router.pushUrl({ url: 'pages/AIPotPage' });
      });

      // 壶指纹识别入口
      Row() {
        Column() {
          Row() {
            Text('✦')
              .fontSize(20)
              .fontColor(HuJiColor.BRAND_ACCENT);
            Text('  壶藏识别')
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY);
            Text('  指纹')
              .fontSize(9)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
              .borderRadius(4)
              .backgroundColor('#33B8743D')
              .margin({ left: 6 });
          };
          Text('拍照识别是壶柜里的哪把壶')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: 6 });
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1);
        Text('›')
          .fontSize(24)
          .fontColor(HuJiColor.BRAND_ACCENT);
      }
      .width('100%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L)
      .border({ width: 1, color: HuJiColor.DIVIDER })
      .margin({ bottom: HuJiSize.SPACE_M })
      .onClick(() => {
        router.pushUrl({ url: 'pages/IdentifyPotPage' });
      });

      // 三个入口
      Row() {
        this.EntryItem('◈', '器型族谱', '133 种', () => {
          router.pushUrl({ url: 'pages/ShapeGraphPage' });
        });
        this.EntryItem('☵', '泥料图鉴', '29 种', () => {
          router.pushUrl({ url: 'pages/ClayGraphPage' });
        });
        this.EntryItem('✦', '师承图谱', '1194 脉络', () => {
          router.pushUrl({ url: 'pages/LineagePage' });
        });
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween);
    }
    .width('92%')
    .padding({ top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_S });
  }

  @Builder
  EntryItem(icon: string, title: string, sub: string, onTap: () => void) {
    Column() {
      Text(icon)
        .fontSize(28)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .margin({ bottom: HuJiSize.SPACE_S });
      Text(title)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY);
      Text(sub)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ top: 4 });
    }
    .layoutWeight(1)
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ left: 4, right: 4 })
    .alignItems(HorizontalAlign.Center)
    .onClick(() => onTap());
  }

  @Builder
  KnowledgeRow(item: KnowledgeItem) {
    Row() {
      Column() {
        Row() {
          Text(item.tag || item.category)
            .fontSize(10)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(8)
            .backgroundColor('#33B8743D');
        }
        Text(item.title)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .margin({ top: HuJiSize.SPACE_S });
        Text(item.summary)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 6 })
          .lineHeight(18);
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      Text('›')
        .fontSize(20)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ left: HuJiSize.SPACE_M });
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_M })
    .alignSelf(ItemAlign.Center)
    .onClick(() => {
      router.pushUrl({ url: HuJiConst.ROUTE_KNOWLEDGE, params: { id: item.id } });
    });
  }
}
