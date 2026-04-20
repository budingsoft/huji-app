import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { LineageGraph } from '../components/LineageGraph';
import { KnowledgeGraphService, LineageNode, CraftsmanDetail, TreeNode } from '../service/KnowledgeGraphService';

/** 扁平化的树行（用于 ForEach 渲染） */
interface FlatTreeRow {
  name: string;
  level: number;
  childCount: number;
  depth: number;
  expanded: boolean;
  hasChildren: boolean;
}

const MAX_SHOW_APPRENTICES = 15;

@Entry
@Component
struct LineagePage {
  @State topMasters: LineageNode[] = [];
  @State selectedName: string = '';
  @State detail: CraftsmanDetail | null = null;
  @State lineageChain: string[] = [];
  @State treeRows: FlatTreeRow[] = [];
  @State searchKeyword: string = '';
  @State searchResults: string[] = [];
  @State loading: boolean = true;
  @State treeVersion: number = 0;
  @State showAllApprentices: boolean = false;
  // 内部树数据
  private treeRoot: TreeNode | null = null;

  aboutToAppear(): void {
    this.loadData();
  }

  private async loadData(): Promise<void> {
    this.loading = true;
    const svc = KnowledgeGraphService.getInstance();
    // 确保已初始化（页面先于 EntryAbility 初始化到达时）
    const ctx = getContext(this) as common.UIAbilityContext;
    await svc.init(ctx);
    this.topMasters = await svc.getTopMasters(50);
    if (this.topMasters.length > 0) {
      await this.selectNode(this.topMasters[0].name);
    }
    this.loading = false;
  }

  private async selectNode(name: string): Promise<void> {
    this.selectedName = name;
    this.showAllApprentices = false;
    const svc = KnowledgeGraphService.getInstance();
    this.detail = await svc.getCraftsmanDetail(name);
    this.lineageChain = await svc.getLineageUp(name);
    this.treeRoot = await svc.buildTree(name);
    this.treeRows = this.flattenTree(this.treeRoot);
    this.treeVersion++;
  }

  private async toggleExpand(row: FlatTreeRow): Promise<void> {
    if (!this.treeRoot || !row.hasChildren) return;
    const node = this.findNode(this.treeRoot, row.name);
    if (!node) return;

    if (node.expanded) {
      node.expanded = false;
      node.children = [];
    } else {
      const svc = KnowledgeGraphService.getInstance();
      const subtree = await svc.buildTree(node.name, node.depth);
      node.expanded = true;
      node.children = subtree.children;
    }
    this.treeRows = this.flattenTree(this.treeRoot);
    this.treeVersion++;
  }

  private findNode(root: TreeNode, name: string): TreeNode | null {
    if (root.name === name) return root;
    for (const child of root.children) {
      const found = this.findNode(child, name);
      if (found) return found;
    }
    return null;
  }

  private flattenTree(node: TreeNode): FlatTreeRow[] {
    const rows: FlatTreeRow[] = [];
    this.flattenRecursive(node, rows, true);
    return rows;
  }

  private flattenRecursive(node: TreeNode, rows: FlatTreeRow[], isRoot: boolean): void {
    // 跳过根节点自身（已在详情卡片中显示）
    if (!isRoot) {
      rows.push({
        name: node.name,
        level: node.level,
        childCount: node.childCount,
        depth: node.depth,
        expanded: node.expanded,
        hasChildren: node.childCount > 0,
      });
    }
    if (node.expanded) {
      // 顶层徒弟限制显示数量
      const children = isRoot && !this.showAllApprentices
        ? node.children.slice(0, MAX_SHOW_APPRENTICES)
        : node.children;
      for (const child of children) {
        this.flattenRecursive(child, rows, false);
      }
    }
  }

  private async doSearch(): Promise<void> {
    const kw = this.searchKeyword.trim();
    if (!kw) {
      this.searchResults = [];
      return;
    }
    const svc = KnowledgeGraphService.getInstance();
    this.searchResults = await svc.searchCraftsman(kw, 30);
  }

  private async selectFromSearch(name: string): Promise<void> {
    await this.selectNode(name);
    this.searchResults = [];
    this.searchKeyword = name;
  }

  private levelBadge(level: number): string {
    if (level >= 9) return '大师';
    if (level >= 7) return '高工';
    if (level >= 5) return '工艺师';
    if (level >= 3) return '助工';
    return '';
  }

  private levelColor(level: number): string {
    if (level >= 9) return HuJiColor.BRAND_ACCENT;
    if (level >= 7) return HuJiColor.SUCCESS;
    if (level >= 5) return HuJiColor.WARNING;
    return HuJiColor.TEXT_TERTIARY;
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '师承图谱' });

      if (this.loading) {
        Column() {
          LoadingProgress().width(40).height(40).color(HuJiColor.BRAND_ACCENT);
          Text('加载知识图谱…')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: HuJiSize.SPACE_M });
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .width('100%');
      } else {
        Scroll() {
          Column() {
            this.SearchBar();

            // 名师快速切换（常驻顶部水平滚动）
            this.TopMastersHorizontal();

            // 师承脉络（向上）
            if (this.lineageChain.length > 1) {
              this.LineageChainView();
            }

            // 当前工艺师详情
            if (this.detail) {
              this.DetailCard();
            }

            // 辐射状关系图
            if (this.detail) {
              this.GraphView();
            }

            // 门下弟子树（向下）
            if (this.treeRows.length > 0) {
              this.TreeView();
            }

            // 完整名师排行（底部）
            this.TopMastersView();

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
  }

  @Builder
  SearchBar() {
    Row() {
      Text('🔍')
        .fontSize(14)
        .margin({ left: 12, right: 6 });
      TextInput({ text: this.searchKeyword, placeholder: '输入即搜索工艺师姓名' })
        .placeholderColor(HuJiColor.TEXT_TERTIARY)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .fontSize(HuJiSize.FONT_BODY_M)
        .backgroundColor('transparent')
        .height(40)
        .layoutWeight(1)
        .padding({ left: 0, right: 0 })
        .onChange((v: string) => {
          this.searchKeyword = v;
          this.doSearch();
        });
      if (this.searchKeyword.length > 0) {
        Text('✕')
          .fontSize(14)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .padding(10)
          .onClick(() => {
            this.searchKeyword = '';
            this.searchResults = [];
          });
      }
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(20)
    .margin({ top: HuJiSize.SPACE_M });

    // 搜索结果下拉
    if (this.searchResults.length > 0) {
      Column() {
        ForEach(this.searchResults, (name: string) => {
          Row() {
            Text(name)
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .layoutWeight(1);
            Text('›')
              .fontSize(16)
              .fontColor(HuJiColor.TEXT_TERTIARY);
          }
          .width('100%')
          .padding(HuJiSize.SPACE_M)
          .onClick(async () => { await this.selectFromSearch(name); });
        }, (name: string) => 'sr-' + name);
      }
      .width('92%')
      .alignSelf(ItemAlign.Center)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_M)
      .margin({ top: 4 })
      .padding({ top: 4, bottom: 4 });
    }
  }

  @Builder
  TopMastersHorizontal() {
    Column() {
      Text('快速切换大师')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ left: HuJiSize.SPACE_S, bottom: HuJiSize.SPACE_S });
      Scroll() {
        Row() {
          ForEach(this.topMasters.slice(0, 20), (node: LineageNode) => {
            Column() {
              // 头像圆点
              Stack({ alignContent: Alignment.Center }) {
                Column()
                  .width(44)
                  .height(44)
                  .borderRadius(22)
                  .backgroundColor(node.name === this.selectedName ? HuJiColor.BRAND_ACCENT : this.levelColor(node.maxTitleLevel))
                  .opacity(node.name === this.selectedName ? 1 : 0.8);
                Text(node.name.charAt(0))
                  .fontSize(18)
                  .fontColor(HuJiColor.TEXT_PRIMARY)
                  .fontWeight(HuJiFont.WEIGHT_BOLD);
              }
              Text(node.name.length > 3 ? node.name.substring(0, 3) : node.name)
                .fontSize(10)
                .fontColor(node.name === this.selectedName ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_SECONDARY)
                .maxLines(1)
                .margin({ top: 4 });
            }
            .width(56)
            .margin({ right: 8 })
            .onClick(async () => { await this.selectNode(node.name); });
          }, (node: LineageNode) => `qs-${node.name}-${node.name === this.selectedName ? 'on' : 'off'}`);
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off);
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .padding(HuJiSize.SPACE_M)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  LineageChainView() {
    Column() {
      Text('师承脉络')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ bottom: HuJiSize.SPACE_S });
      Scroll() {
        Row() {
          ForEach(this.lineageChain, (name: string, idx: number) => {
            Text(name)
              .fontSize(name === this.selectedName ? HuJiSize.FONT_BODY_L : HuJiSize.FONT_BODY_M)
              .fontWeight(name === this.selectedName ? HuJiFont.WEIGHT_BOLD : HuJiFont.WEIGHT_REGULAR)
              .fontColor(name === this.selectedName ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_SECONDARY)
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(8)
              .backgroundColor(name === this.selectedName ? '#33B8743D' : 'transparent')
              .onClick(async () => { await this.selectNode(name); });
            if (idx < this.lineageChain.length - 1) {
              Text('→')
                .fontSize(14)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .margin({ left: 4, right: 4 });
            }
          }, (name: string, idx: number) => `chain-${idx}-${name}-${name === this.selectedName ? 'sel' : ''}`);
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off);
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_L });
  }

  @Builder
  DetailCard() {
    Column() {
      Row() {
        Text(this.detail!.name)
          .fontSize(HuJiSize.FONT_TITLE_M)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        if (this.levelBadge(this.detail!.maxTitleLevel)) {
          Text(this.levelBadge(this.detail!.maxTitleLevel))
            .fontSize(10)
            .fontColor(this.detail!.maxTitleLevel >= 9 ? HuJiColor.TEXT_INVERSE : this.levelColor(this.detail!.maxTitleLevel))
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(6)
            .backgroundColor(this.detail!.maxTitleLevel >= 9 ? HuJiColor.BRAND_ACCENT : '#33B8743D')
            .margin({ left: 8 });
        }
      }

      if (this.detail!.era || this.detail!.hometown) {
        Text(`${this.detail!.era || ''}${this.detail!.era && this.detail!.hometown ? ' · ' : ''}${this.detail!.hometown || ''}`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 4 });
      }

      if (this.detail!.titles.length > 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.detail!.titles.slice(0, 4), (title: string) => {
            Text(title)
              .fontSize(11)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .borderRadius(8)
              .backgroundColor('#33B8743D')
              .margin({ right: 6, top: 6 });
          }, (t: string) => 'title-' + t);
        }
        .margin({ top: HuJiSize.SPACE_S });
      }

      if (this.detail!.masters && this.detail!.masters.length > 0) {
        Row() {
          Text('师承')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .width(45);
          Column() {
            ForEach(this.detail!.masters, (m: string, idx: number) => {
              Row() {
                Text(`${m}`)
                  .fontSize(HuJiSize.FONT_BODY_M)
                  .fontColor(HuJiColor.BRAND_ACCENT);
                Text(' ›')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY);
              }
              .padding({ top: 2, bottom: 2 })
              .onClick(async () => { await this.selectNode(m); });
            }, (m: string) => `master-${m}`);
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1);
        }
        .margin({ top: HuJiSize.SPACE_M })
        .alignItems(VerticalAlign.Top);
      }

      if (this.detail!.works.length > 0) {
        Row() {
          Text('代表作')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .width(45);
          Text(this.detail!.works.slice(0, 5).map(w => `《${w}》`).join(' '))
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .layoutWeight(1);
        }
        .margin({ top: HuJiSize.SPACE_S })
        .alignItems(VerticalAlign.Top);
      }
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  GraphView() {
    Column() {
      Row() {
        Text('关系图谱')
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .layoutWeight(1);
        Text('点击节点切换中心')
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY);
      }
      .width('100%')
      .margin({ bottom: HuJiSize.SPACE_M });

      LineageGraph({
        centerName: this.detail!.name,
        centerLevel: this.detail!.maxTitleLevel,
        masters: this.detail!.masters,
        apprentices: this.detail!.apprentices,
        onNodeTap: async (name: string) => { await this.selectNode(name); },
      });
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  TreeView() {
    Column() {
      Row() {
        Text(`门下弟子 (${this.detail?.apprentices.length ?? 0})`)
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .layoutWeight(1);
        Text('点击 ▶ 展开徒弟的徒弟')
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY);
      }
      .width('100%')
      .margin({ bottom: HuJiSize.SPACE_M });

      ForEach(this.treeRows, (row: FlatTreeRow) => {
        Row() {
          // 缩进 + 树线
          Row().width(row.depth * 24);

          // 展开/收起按钮
          if (row.hasChildren) {
            Text(row.expanded ? '▼' : '▶')
              .fontSize(12)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .width(20)
              .onClick(async () => { await this.toggleExpand(row); });
          } else {
            Text('·')
              .fontSize(14)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .width(20)
              .textAlign(TextAlign.Center);
          }

          // 节点圆点（按等级着色）
          Column()
            .width(8)
            .height(8)
            .borderRadius(4)
            .backgroundColor(this.levelColor(row.level))
            .margin({ right: 8 });

          // 名字
          Text(row.name)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .layoutWeight(1)
            .onClick(async () => { await this.selectNode(row.name); });

          // 职称标签
          if (this.levelBadge(row.level)) {
            Text(this.levelBadge(row.level))
              .fontSize(9)
              .fontColor(this.levelColor(row.level))
              .padding({ left: 4, right: 4, top: 1, bottom: 1 })
              .borderRadius(4)
              .backgroundColor('#22B8743D');
          }

          // 徒弟数
          if (row.childCount > 0) {
            Text(`${row.childCount}`)
              .fontSize(10)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .margin({ left: 6 });
          }
        }
        .width('100%')
        .padding({ top: 8, bottom: 8 });
      }, (row: FlatTreeRow) => `tree-${row.depth}-${row.name}-${row.expanded ? 'on' : 'off'}-${this.treeVersion}`);

      // "展开全部"按钮
      if (!this.showAllApprentices
          && this.detail
          && this.detail.apprentices.length > MAX_SHOW_APPRENTICES) {
        Row() {
          Text(`展开全部 ${this.detail.apprentices.length} 位弟子 ▾`)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.BRAND_ACCENT);
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_S })
        .onClick(() => {
          this.showAllApprentices = true;
          if (this.treeRoot) {
            this.treeRows = this.flattenTree(this.treeRoot);
            this.treeVersion++;
          }
        });
      }
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  TopMastersView() {
    Column() {
      Text('紫砂名家 · 职称排行')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ bottom: HuJiSize.SPACE_M });

      ForEach(this.topMasters, (node: LineageNode, idx: number) => {
        Row() {
          Text(`${idx + 1}`)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(idx < 3 ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
            .fontWeight(idx < 3 ? HuJiFont.WEIGHT_BOLD : HuJiFont.WEIGHT_REGULAR)
            .width(28)
            .textAlign(TextAlign.Center);
          Text(node.name)
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .fontWeight(node.name === this.selectedName ? HuJiFont.WEIGHT_BOLD : HuJiFont.WEIGHT_REGULAR)
            .layoutWeight(1);
          if (this.levelBadge(node.maxTitleLevel)) {
            Text(this.levelBadge(node.maxTitleLevel))
              .fontSize(10)
              .fontColor(this.levelColor(node.maxTitleLevel))
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(6)
              .backgroundColor('#33B8743D')
              .margin({ right: 8 });
          }
          if (node.apprenticeCount > 0) {
            Text(`${node.apprenticeCount} 徒`)
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(HuJiColor.TEXT_TERTIARY);
          }
        }
        .width('100%')
        .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M })
        .onClick(async () => { await this.selectNode(node.name); });

        if (idx < this.topMasters.length - 1) {
          Divider().color(HuJiColor.DIVIDER);
        }
      }, (node: LineageNode, idx: number) => `tm-${idx}-${node.name}-${node.name === this.selectedName ? 'sel' : ''}`);
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_XL });
  }
}
