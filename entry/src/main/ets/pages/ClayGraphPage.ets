import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { KnowledgeGraphService, ClayInfo } from '../service/KnowledgeGraphService';

interface ClayGroup {
  category: string;
  color: string;
  clays: ClayInfo[];
  expanded: boolean;
}

@Entry
@Component
struct ClayGraphPage {
  @State groups: ClayGroup[] = [];
  @State selectedClay: ClayInfo | null = null;
  @State loading: boolean = true;
  @State version: number = 0;

  aboutToAppear(): void {
    this.loadData();
  }

  private async loadData(): Promise<void> {
    this.loading = true;
    const svc = KnowledgeGraphService.getInstance();
    const ctx = getContext(this) as common.UIAbilityContext;
    await svc.init(ctx);
    const all = await svc.getAllClays();

    const catOrder: string[] = ['紫泥', '红泥', '段泥', '绿泥', '黑泥', '其他'];
    const catColors: Record<string, string> = {
      '紫泥': '#6B3A5C',
      '红泥': '#A0422A',
      '段泥': '#C4A35A',
      '绿泥': '#5A7A4A',
      '黑泥': '#3A3A3A',
      '其他': '#7A6F60',
    };

    const groupMap = new Map<string, ClayInfo[]>();
    for (const cat of catOrder) {
      groupMap.set(cat, []);
    }
    for (const c of all) {
      const cat = c.category || '其他';
      if (!groupMap.has(cat)) groupMap.set(cat, []);
      groupMap.get(cat)!.push(c);
    }

    const list: ClayGroup[] = [];
    for (const cat of catOrder) {
      const clays = groupMap.get(cat);
      if (clays && clays.length > 0) {
        list.push({
          category: cat,
          color: catColors[cat] || '#7A6F60',
          clays: clays,
          expanded: true,
        });
      }
    }
    this.groups = list;
    this.loading = false;
  }

  private toggleGroup(idx: number): void {
    const updated: ClayGroup[] = [];
    for (let i = 0; i < this.groups.length; i++) {
      const g = this.groups[i];
      updated.push({
        category: g.category,
        color: g.color,
        clays: g.clays,
        expanded: i === idx ? !g.expanded : g.expanded,
      });
    }
    this.groups = updated;
    this.version++;
  }

  build() {
    Stack() {
      // ==== 主页面 ====
      Column() {
        Row().height(44);
        HuJiNavBar({ title: '泥料图鉴' });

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
              // 矿区总览
              Column() {
                Text('宜兴紫砂矿区')
                  .fontSize(HuJiSize.FONT_TITLE_S)
                  .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                  .fontColor(HuJiColor.TEXT_PRIMARY);
                Text('黄龙山 · 青龙山 · 赵庄 · 红卫 · 小煤窑')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ top: 4 });

                Row() {
                  ForEach(this.groups, (g: ClayGroup) => {
                    Column() {
                      Column()
                        .width(24)
                        .height(24)
                        .borderRadius(12)
                        .backgroundColor(g.color);
                      Text(`${g.clays.length}`)
                        .fontSize(HuJiSize.FONT_BODY_M)
                        .fontWeight(HuJiFont.WEIGHT_BOLD)
                        .fontColor(HuJiColor.TEXT_PRIMARY)
                        .margin({ top: 4 });
                      Text(g.category)
                        .fontSize(10)
                        .fontColor(HuJiColor.TEXT_TERTIARY)
                        .margin({ top: 2 });
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Center);
                  }, (g: ClayGroup) => 'mine-' + g.category);
                }
                .width('100%')
                .margin({ top: HuJiSize.SPACE_L });
              }
              .width('92%')
              .alignSelf(ItemAlign.Center)
              .padding(HuJiSize.SPACE_L)
              .backgroundColor(HuJiColor.SURFACE)
              .borderRadius(HuJiSize.RADIUS_L)
              .margin({ top: HuJiSize.SPACE_M })
              .alignItems(HorizontalAlign.Start);

              // 泥料分组 —— 直接 ForEach，不用 @Builder
              ForEach(this.groups, (group: ClayGroup, idx: number) => {
                Column() {
                  // 分组头
                  Row() {
                    Column()
                      .width(12)
                      .height(12)
                      .borderRadius(6)
                      .backgroundColor(group.color)
                      .margin({ right: 10 });
                    Text(group.category)
                      .fontSize(HuJiSize.FONT_TITLE_S)
                      .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                      .fontColor(HuJiColor.TEXT_PRIMARY)
                      .layoutWeight(1);
                    Text(`${group.clays.length} 种`)
                      .fontSize(HuJiSize.FONT_CAPTION)
                      .fontColor(HuJiColor.TEXT_TERTIARY);
                    Text(group.expanded ? '▼' : '▶')
                      .fontSize(12)
                      .fontColor(HuJiColor.TEXT_TERTIARY)
                      .margin({ left: 8 });
                  }
                  .width('100%')
                  .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M })
                  .onClick(() => { this.toggleGroup(idx); });

                  if (group.expanded) {
                    ForEach(group.clays, (clay: ClayInfo) => {
                      Row() {
                        // 泥料样图缩略图
                        Image($rawfile(`clays/${clay.name}.jpg`))
                          .width(64)
                          .height(64)
                          .borderRadius(HuJiSize.RADIUS_M)
                          .objectFit(ImageFit.Cover)
                          .backgroundColor(group.color)
                          .margin({ right: 12 })
                          .alt($rawfile(`clays/${clay.name}.jpg`));

                        Column() {
                          Text(clay.name)
                            .fontSize(HuJiSize.FONT_BODY_L)
                            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                            .fontColor(HuJiColor.TEXT_PRIMARY);
                          if (clay.color || clay.mine) {
                            Text(`${clay.color ? clay.color.substring(0, 18) : ''}${clay.color && clay.mine ? ' · ' : ''}${clay.mine ? clay.mine.substring(0, 12) : ''}`)
                              .fontSize(10)
                              .fontColor(HuJiColor.TEXT_TERTIARY)
                              .margin({ top: 4 })
                              .maxLines(2)
                              .textOverflow({ overflow: TextOverflow.Ellipsis });
                          }
                        }
                        .alignItems(HorizontalAlign.Start)
                        .layoutWeight(1);

                        Text('›')
                          .fontSize(18)
                          .fontColor(HuJiColor.TEXT_TERTIARY);
                      }
                      .width('100%')
                      .padding({ top: 10, bottom: 10 })
                      .onClick(() => { this.selectedClay = clay; });
                    }, (clay: ClayInfo) => 'clay-' + group.category + '-' + clay.name);
                  }
                }
                .width('92%')
                .alignSelf(ItemAlign.Center)
                .padding(HuJiSize.SPACE_L)
                .backgroundColor(HuJiColor.SURFACE)
                .borderRadius(HuJiSize.RADIUS_L)
                .margin({ top: HuJiSize.SPACE_M });
              }, (g: ClayGroup) => `grp-${g.category}-${g.expanded ? 'on' : 'off'}-${this.version}`);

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
      if (this.selectedClay) {
        Column() {
          Column()
            .width('100%')
            .layoutWeight(1)
            .backgroundColor('#80000000')
            .onClick(() => { this.selectedClay = null; });

          Column() {
            Row() {
              Text(this.selectedClay!.name)
                .fontSize(HuJiSize.FONT_TITLE_M)
                .fontWeight(HuJiFont.WEIGHT_BOLD)
                .fontColor(HuJiColor.TEXT_PRIMARY)
                .layoutWeight(1);
              if (this.selectedClay!.category) {
                Text(this.selectedClay!.category)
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
                .onClick(() => { this.selectedClay = null; });
            }
            .width('100%')
            .padding({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L, top: HuJiSize.SPACE_L });

            Scroll() {
              Column() {
                // 泥料大图
                Image($rawfile(`clays/${this.selectedClay!.name}.jpg`))
                  .width('100%')
                  .height(220)
                  .borderRadius(HuJiSize.RADIUS_L)
                  .objectFit(ImageFit.Cover)
                  .margin({ top: HuJiSize.SPACE_M });
                Text('AI 生成示意图（石瓢壶型）')
                  .fontSize(10)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .opacity(0.6)
                  .margin({ top: 4 });

                if (this.selectedClay!.color) {
                  Text('颜色')
                    .fontSize(HuJiSize.FONT_CAPTION)
                    .fontColor(HuJiColor.TEXT_TERTIARY)
                    .margin({ top: HuJiSize.SPACE_L });
                  Text(this.selectedClay!.color)
                    .fontSize(HuJiSize.FONT_BODY_M)
                    .fontColor(HuJiColor.TEXT_PRIMARY)
                    .margin({ top: 4 });
                }

                if (this.selectedClay!.mine) {
                  Text('矿区')
                    .fontSize(HuJiSize.FONT_CAPTION)
                    .fontColor(HuJiColor.TEXT_TERTIARY)
                    .margin({ top: HuJiSize.SPACE_M });
                  Text(this.selectedClay!.mine)
                    .fontSize(HuJiSize.FONT_BODY_M)
                    .fontColor(HuJiColor.TEXT_PRIMARY)
                    .margin({ top: 4 });
                }

                if (this.selectedClay!.description) {
                  Text('详细介绍')
                    .fontSize(HuJiSize.FONT_CAPTION)
                    .fontColor(HuJiColor.TEXT_TERTIARY)
                    .margin({ top: HuJiSize.SPACE_L });
                  Text(this.selectedClay!.description)
                    .fontSize(HuJiSize.FONT_BODY_M)
                    .fontColor(HuJiColor.TEXT_SECONDARY)
                    .lineHeight(22)
                    .margin({ top: 4 });
                }

                if (this.selectedClay!.suitableTea) {
                  Text('适泡茶类')
                    .fontSize(HuJiSize.FONT_CAPTION)
                    .fontColor(HuJiColor.TEXT_TERTIARY)
                    .margin({ top: HuJiSize.SPACE_L });
                  Text(this.selectedClay!.suitableTea)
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
