import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { KnowledgeGraphService, ShapeInfo } from '../service/KnowledgeGraphService';

interface ShapeCategory {
  name: string;
  icon: string;
  shapes: ShapeInfo[];
  expanded: boolean;
}

@Entry
@Component
struct ShapeGraphPage {
  @State categories: ShapeCategory[] = [];
  @State selectedShape: ShapeInfo | null = null;
  @State loading: boolean = true;
  @State version: number = 0;  // 强制刷新用

  aboutToAppear(): void {
    this.loadData();
  }

  private async loadData(): Promise<void> {
    this.loading = true;
    const svc = KnowledgeGraphService.getInstance();
    const ctx = getContext(this) as common.UIAbilityContext;
    await svc.init(ctx);
    const all = await svc.getAllShapes();

    const catOrder: string[] = ['圆器', '方器', '花塑器', '筋纹器', '提梁', '其他'];
    const icons: Record<string, string> = {
      '圆器': '○', '方器': '□', '花塑器': '❀', '筋纹器': '※', '提梁': '⌒', '其他': '◇'
    };

    const catMap = new Map<string, ShapeInfo[]>();
    for (const cat of catOrder) {
      catMap.set(cat, []);
    }
    for (const s of all) {
      const cat = s.category || '其他';
      if (!catMap.has(cat)) catMap.set(cat, []);
      catMap.get(cat)!.push(s);
    }

    const list: ShapeCategory[] = [];
    for (const cat of catOrder) {
      const shapes = catMap.get(cat);
      if (shapes && shapes.length > 0) {
        list.push({
          name: cat,
          icon: icons[cat] || '◇',
          shapes: shapes,
          expanded: cat === '圆器',
        });
      }
    }
    this.categories = list;
    this.loading = false;
  }

  private toggleCategory(idx: number): void {
    // 重新构造数组触发 @State 刷新
    const updated: ShapeCategory[] = [];
    for (let i = 0; i < this.categories.length; i++) {
      const cat = this.categories[i];
      updated.push({
        name: cat.name,
        icon: cat.icon,
        shapes: cat.shapes,
        expanded: i === idx ? !cat.expanded : cat.expanded,
      });
    }
    this.categories = updated;
    this.version++;
  }

  build() {
    Stack() {
      // ==== 主页面 ====
      Column() {
        Row().height(44);
        HuJiNavBar({ title: '器型族谱' });

        if (this.loading) {
          Column() {
            LoadingProgress().width(40).height(40).color(HuJiColor.BRAND_ACCENT);
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .width('100%');
        } else {
          Scroll() {
            Column() {
              // 概览条
              Row() {
                ForEach(this.categories, (cat: ShapeCategory) => {
                  Column() {
                    Text(cat.icon)
                      .fontSize(22)
                      .fontColor(HuJiColor.BRAND_ACCENT);
                    Text(`${cat.shapes.length}`)
                      .fontSize(HuJiSize.FONT_TITLE_S)
                      .fontWeight(HuJiFont.WEIGHT_BOLD)
                      .fontColor(HuJiColor.TEXT_PRIMARY)
                      .margin({ top: 2 });
                    Text(cat.name)
                      .fontSize(10)
                      .fontColor(HuJiColor.TEXT_TERTIARY)
                      .margin({ top: 2 });
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Center);
                }, (cat: ShapeCategory) => 'ov-' + cat.name);
              }
              .width('92%')
              .alignSelf(ItemAlign.Center)
              .padding(HuJiSize.SPACE_L)
              .backgroundColor(HuJiColor.SURFACE)
              .borderRadius(HuJiSize.RADIUS_L)
              .margin({ top: HuJiSize.SPACE_M });

              // 分类列表 —— 直接写 ForEach 内容，不用 @Builder
              ForEach(this.categories, (cat: ShapeCategory, idx: number) => {
                Column() {
                  // 分类头
                  Row() {
                    Text(cat.icon)
                      .fontSize(20)
                      .fontColor(HuJiColor.BRAND_ACCENT)
                      .width(30);
                    Text(cat.name)
                      .fontSize(HuJiSize.FONT_TITLE_S)
                      .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                      .fontColor(HuJiColor.TEXT_PRIMARY)
                      .layoutWeight(1);
                    Text(`${cat.shapes.length} 种`)
                      .fontSize(HuJiSize.FONT_CAPTION)
                      .fontColor(HuJiColor.TEXT_TERTIARY);
                    Text(cat.expanded ? '▼' : '▶')
                      .fontSize(12)
                      .fontColor(HuJiColor.TEXT_TERTIARY)
                      .margin({ left: 8 });
                  }
                  .width('100%')
                  .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M })
                  .onClick(() => { this.toggleCategory(idx); });

                  // 展开后的器型网格
                  if (cat.expanded) {
                    Flex({ wrap: FlexWrap.Wrap }) {
                      ForEach(cat.shapes, (shape: ShapeInfo) => {
                        Column() {
                          Text(shape.name.charAt(0))
                            .fontSize(24)
                            .fontWeight(HuJiFont.WEIGHT_BOLD)
                            .fontColor(HuJiColor.BRAND_ACCENT)
                            .opacity(0.8);
                          Text(shape.name)
                            .fontSize(HuJiSize.FONT_BODY_M)
                            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                            .fontColor(HuJiColor.TEXT_PRIMARY)
                            .margin({ top: 4 })
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis });
                          if (shape.features) {
                            Text(shape.features.substring(0, 12))
                              .fontSize(10)
                              .fontColor(HuJiColor.TEXT_TERTIARY)
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                              .margin({ top: 2 });
                          }
                        }
                        .width('30%')
                        .height(96)
                        .padding(HuJiSize.SPACE_S)
                        .margin({ right: '3%', bottom: HuJiSize.SPACE_S })
                        .backgroundColor(HuJiColor.BG_SECONDARY)
                        .borderRadius(HuJiSize.RADIUS_M)
                        .alignItems(HorizontalAlign.Center)
                        .justifyContent(FlexAlign.Center)
                        .onClick(() => { this.selectedShape = shape; });
                      }, (shape: ShapeInfo) => 'shape-' + cat.name + '-' + shape.name);
                    }
                    .margin({ top: HuJiSize.SPACE_S });
                  }
                }
                .width('92%')
                .alignSelf(ItemAlign.Center)
                .padding(HuJiSize.SPACE_L)
                .backgroundColor(HuJiColor.SURFACE)
                .borderRadius(HuJiSize.RADIUS_L)
                .margin({ top: HuJiSize.SPACE_M });
              }, (cat: ShapeCategory) => `cat-${cat.name}-${cat.expanded ? 'on' : 'off'}-${this.version}`);

              Row().height(80);
            }
            .width('100%');
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring);
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(HuJiColor.BG_PRIMARY);

      // ==== 弹窗层 ====
      if (this.selectedShape) {
        Column() {
          Column()
            .width('100%')
            .layoutWeight(1)
            .backgroundColor('#80000000')
            .onClick(() => { this.selectedShape = null; });

          Column() {
            Row() {
              Text(this.selectedShape!.fullName || this.selectedShape!.name)
                .fontSize(HuJiSize.FONT_TITLE_M)
                .fontWeight(HuJiFont.WEIGHT_BOLD)
                .fontColor(HuJiColor.TEXT_PRIMARY)
                .layoutWeight(1);
              if (this.selectedShape!.category) {
                Text(this.selectedShape!.category)
                  .fontSize(10)
                  .fontColor(HuJiColor.BRAND_ACCENT)
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  .borderRadius(6)
                  .backgroundColor('#33B8743D');
              }
              Text('×')
                .fontSize(24)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .margin({ left: 12 })
                .onClick(() => { this.selectedShape = null; });
            }
            .width('100%')
            .padding({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L, top: HuJiSize.SPACE_L });

            Scroll() {
              Column() {
                if (this.selectedShape!.features) {
                  Text('特征')
                    .fontSize(HuJiSize.FONT_CAPTION)
                    .fontColor(HuJiColor.TEXT_TERTIARY)
                    .margin({ top: HuJiSize.SPACE_M });
                  Text(this.selectedShape!.features)
                    .fontSize(HuJiSize.FONT_BODY_M)
                    .fontColor(HuJiColor.TEXT_PRIMARY)
                    .lineHeight(22)
                    .margin({ top: 4 });
                }

                if (this.selectedShape!.description && this.selectedShape!.description !== this.selectedShape!.features) {
                  Text('介绍')
                    .fontSize(HuJiSize.FONT_CAPTION)
                    .fontColor(HuJiColor.TEXT_TERTIARY)
                    .margin({ top: HuJiSize.SPACE_L });
                  Text(this.selectedShape!.description)
                    .fontSize(HuJiSize.FONT_BODY_M)
                    .fontColor(HuJiColor.TEXT_SECONDARY)
                    .lineHeight(22)
                    .margin({ top: 4 });
                }

                if (this.selectedShape!.suitableTea) {
                  Text('适泡茶类')
                    .fontSize(HuJiSize.FONT_CAPTION)
                    .fontColor(HuJiColor.TEXT_TERTIARY)
                    .margin({ top: HuJiSize.SPACE_L });
                  Text(this.selectedShape!.suitableTea)
                    .fontSize(HuJiSize.FONT_BODY_M)
                    .fontColor(HuJiColor.BRAND_ACCENT)
                    .margin({ top: 4 });
                }

                Row().height(32);
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            }
            .layoutWeight(1)
            .scrollBar(BarState.Off);
          }
          .width('100%')
          .height('65%')
          .backgroundColor(HuJiColor.BG_SECONDARY)
          .borderRadius({ topLeft: HuJiSize.RADIUS_XL, topRight: HuJiSize.RADIUS_XL });
        }
        .width('100%')
        .height('100%');
      }
    }
    .width('100%')
    .height('100%');
  }
}
