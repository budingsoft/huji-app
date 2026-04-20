import { router, promptAction } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst, POT_SHAPES, POT_CLAYS } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';
import { Pot } from '../model/Pot';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';
import { EmptyState } from '../components/EmptyState';

/** 陈列柜分组 */
class CabinetGroup {
  title: string = '';
  pots: Pot[] = [];
  constructor(title: string, pots: Pot[]) {
    this.title = title;
    this.pots = pots;
  }
}

@Component
export struct CabinetPage {
  // 父组件 MainTabPage 传入的刷新令牌:onPageShow 时会 +1 触发 @Watch
  // 这是主刷新通道,比 @StorageLink 的跨组件 @Watch 更可靠
  @Prop @Watch('onRefreshTokenChange') refreshToken: number = 0;
  // 备用刷新通道(保留,即使 ArkTS 版本兼容性有差,也有一条路能通)
  @StorageLink('globalRefreshKey') @Watch('onRefreshKeyChange') refreshKey: number = 0;
  @State allPots: Pot[] = [];
  @State pots: Pot[] = [];            // 过滤+排序后的显示列表(扁平)
  @State groups: CabinetGroup[] = []; // 分组后的显示结构(陈列柜视图)
  @State sortMode: number = 0;        // 0=最近养护 1=添加时间 2=按名称
  @State viewMode: number = 0;        // 0=网格 1=列表
  @State groupMode: number = 0;       // 0=不分组 1=按年份 2=按器型 3=按泥料 4=按作者
  @State searchOpen: boolean = false;
  @State keyword: string = '';
  @State filterShapes: string[] = [];
  @State filterClays: string[] = [];
  @State showFilterSheet: boolean = false;
  // 渲染版本号:每次 refresh() 自增,拼到 ForEach key 里,强制重建 GridBlock/ListBlock 子树
  // 否则不分组场景下 key 永远是 '__all__',ForEach 会缓存子组件不刷新
  @State renderVersion: number = 0;

  private static readonly GROUP_LABELS: string[] = ['分组', '年份', '器型', '泥料', '作者'];

  aboutToAppear(): void {
    this.refresh();
  }

  /** 父组件 refreshToken 变化(MainTabPage 每次 onPageShow / Tab 切换时触发)*/
  onRefreshTokenChange(): void {
    this.refresh();
  }

  /** AppStorage refreshKey 变化(跨组件备用通道)*/
  onRefreshKeyChange(): void {
    this.refresh();
  }

  private refresh(): void {
    this.allPots = PotRepository.getInstance().list();
    this.rebuild();
    this.renderVersion++;  // 强制 ForEach 重建子树
  }

  /** 过滤 + 排序,重建显示列表 */
  private rebuild(): void {
    const kw = this.keyword.trim().toLowerCase();
    let list = this.allPots.filter((p: Pot) => {
      if (kw) {
        const hay = (p.name + ' ' + p.shape + ' ' + p.clay + ' ' + p.author).toLowerCase();
        if (hay.indexOf(kw) < 0) return false;
      }
      if (this.filterShapes.length > 0 && this.filterShapes.indexOf(p.shape) < 0) return false;
      if (this.filterClays.length > 0 && this.filterClays.indexOf(p.clay) < 0) return false;
      return true;
    });

    const rr = RecordRepository.getInstance();
    const sortMode = this.sortMode;
    list = list.slice().sort((a: Pot, b: Pot) => {
      // 置顶永远浮顶
      if (a.pinned !== b.pinned) return a.pinned ? -1 : 1;
      if (sortMode === 1) return b.createdAt - a.createdAt;
      if (sortMode === 2) return a.name.localeCompare(b.name);
      // 默认:最近养护时间降序,无记录的退化为 createdAt
      const ta = rr.latestTsOfPot(a.id) || a.createdAt;
      const tb = rr.latestTsOfPot(b.id) || b.createdAt;
      return tb - ta;
    });
    this.pots = list;
    this.groups = this.groupList(list);
  }

  /** 把已排序列表按 groupMode 切成分组 */
  private groupList(list: Pot[]): CabinetGroup[] {
    if (this.groupMode === 0 || list.length === 0) {
      return [new CabinetGroup('', list)];
    }
    const keyOf = (p: Pot): string => {
      if (this.groupMode === 1) {
        const ts = p.createdAt || Date.now();
        return `${new Date(ts).getFullYear()} 年入藏`;
      }
      if (this.groupMode === 2) return p.shape || '未分类';
      if (this.groupMode === 3) return p.clay || '未分类';
      if (this.groupMode === 4) return p.author || '佚名';
      return '';
    };
    // 保持已排序顺序,按首次出现的 key 分组
    const map = new Map<string, Pot[]>();
    const order: string[] = [];
    for (const p of list) {
      const k = keyOf(p);
      if (!map.has(k)) {
        map.set(k, []);
        order.push(k);
      }
      map.get(k)!.push(p);
    }
    // 对"按年份"做降序排列(最新入藏靠上)
    if (this.groupMode === 1) {
      order.sort((a, b) => b.localeCompare(a));
    }
    const out: CabinetGroup[] = [];
    for (const k of order) {
      out.push(new CabinetGroup(k, map.get(k)!));
    }
    return out;
  }

  private hasActiveFilter(): boolean {
    return this.filterShapes.length > 0 || this.filterClays.length > 0;
  }

  private toggleInList(arr: string[], v: string): string[] {
    const next = arr.slice();
    const idx = next.indexOf(v);
    if (idx >= 0) next.splice(idx, 1);
    else next.push(v);
    return next;
  }

  build() {
    Column() {
      Row().height(44);
      this.TopBar();
      if (this.searchOpen) this.SearchBar();
      this.ToolRow();

      if (this.allPots.length === 0) {
        EmptyState({
          title: '壶柜空空',
          subtitle: '收藏第一把紫砂壶,开启你的养壶之旅',
          actionText: '+ 添加新壶',
          onAction: () => {
            router.pushUrl({ url: HuJiConst.ROUTE_ADD_POT });
          }
        });
      } else if (this.pots.length === 0) {
        Column() {
          Text('没有匹配的壶')
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: HuJiSize.SPACE_HUGE });
          Text('换个关键词或清空筛选试试')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .opacity(0.6)
            .margin({ top: 6 });
        }
        .width('100%')
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Center);
      } else {
        Scroll() {
          Column() {
            ForEach(this.groups, (g: CabinetGroup) => {
              if (g.title) this.ShelfDivider(g.title, g.pots.length);
              if (this.viewMode === 0) {
                this.GridBlock(g.pots);
              } else {
                this.ListBlock(g.pots);
              }
            }, (g: CabinetGroup) => `v${this.renderVersion}_${g.title || '__all__'}`);
            Row().height(120);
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
    .backgroundColor(HuJiColor.BG_PRIMARY)
    .bindSheet($$this.showFilterSheet, this.FilterSheet(), {
      height: 520,
      backgroundColor: HuJiColor.SURFACE,
      showClose: false,
      dragBar: true
    });
  }

  @Builder
  TopBar() {
    Row() {
      Text('壶柜')
        .fontSize(HuJiSize.FONT_TITLE_L)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1);
      Text(this.searchOpen ? '×' : '🔍')
        .fontSize(this.searchOpen ? 24 : 18)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .padding({ left: 12, right: 12 })
        .onClick(() => {
          this.searchOpen = !this.searchOpen;
          if (!this.searchOpen && this.keyword) {
            this.keyword = '';
            this.rebuild();
          }
        });
      Text(this.viewMode === 0 ? '☰' : '⊞')
        .fontSize(20)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .padding({ left: 10, right: 10 })
        .onClick(() => {
          this.viewMode = this.viewMode === 0 ? 1 : 0;
        });
      Text('◈')
        .fontSize(18)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .padding({ left: 10, right: 10 })
        .onClick(() => {
          router.pushUrl({ url: HuJiConst.ROUTE_GALLERY });
        });
      Text('+')
        .fontSize(28)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .padding({ left: 10, right: 4 })
        .onClick(() => {
          router.pushUrl({ url: HuJiConst.ROUTE_ADD_POT });
        });
    }
    .width('100%')
    .padding({
      left: HuJiSize.SPACE_XL,
      right: HuJiSize.SPACE_XL,
      top: HuJiSize.SPACE_L,
      bottom: HuJiSize.SPACE_S
    });
  }

  @Builder
  SearchBar() {
    Row() {
      Text('🔍')
        .fontSize(14)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ left: 12, right: 8 });
      TextInput({ text: this.keyword, placeholder: '搜索壶名 / 器型 / 泥料 / 作者' })
        .placeholderColor(HuJiColor.TEXT_TERTIARY)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .fontSize(HuJiSize.FONT_BODY_M)
        .backgroundColor('#00000000')
        .layoutWeight(1)
        .height(40)
        .onChange((v: string) => {
          this.keyword = v;
          this.rebuild();
        });
      if (this.keyword.length > 0) {
        Text('×')
          .fontSize(20)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .padding({ left: 8, right: 12 })
          .onClick(() => {
            this.keyword = '';
            this.rebuild();
          });
      }
    }
    .width('92%')
    .height(44)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(22)
    .alignSelf(ItemAlign.Center)
    .margin({ bottom: HuJiSize.SPACE_M });
  }

  @Builder
  ToolRow() {
    Row() {
      this.SortChip('最近养护', 0);
      this.SortChip('添加时间', 1);
      this.SortChip('按名称', 2);
      Blank().layoutWeight(1);
      Text(`${this.pots.length}/${this.allPots.length} 把`)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY);
    }
    .width('100%')
    .padding({
      left: HuJiSize.SPACE_XL,
      right: HuJiSize.SPACE_XL,
      bottom: HuJiSize.SPACE_S
    });

    // 第二行:分组 + 筛选(保持呼吸空间)
    Row() {
      Text((this.groupMode !== 0 ? '分组·' : '') + CabinetPage.GROUP_LABELS[this.groupMode] + '  ▾')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(this.groupMode !== 0 ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .borderRadius(14)
        .backgroundColor(this.groupMode !== 0 ? '#33B8743D' : '#00000000')
        .border(this.groupMode !== 0
          ? { width: 0.5, color: HuJiColor.BRAND_ACCENT }
          : { width: 0, color: '#00000000' })
        .margin({ right: 8 })
        .bindMenu(this.GroupMenu());

      Text(this.hasActiveFilter() ? `筛选·${this.filterShapes.length + this.filterClays.length}` : '筛选')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(this.hasActiveFilter() ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .borderRadius(14)
        .backgroundColor(this.hasActiveFilter() ? '#33B8743D' : '#00000000')
        .border(this.hasActiveFilter()
          ? { width: 0.5, color: HuJiColor.BRAND_ACCENT }
          : { width: 0, color: '#00000000' })
        .onClick(() => {
          this.showFilterSheet = true;
        });

      Blank().layoutWeight(1);

      if (this.groupMode !== 0) {
        Text(`${this.groups.length} 层陈列`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .opacity(0.8);
      }
    }
    .width('100%')
    .padding({
      left: HuJiSize.SPACE_XL,
      right: HuJiSize.SPACE_XL,
      bottom: HuJiSize.SPACE_M
    });
  }

  @Builder
  GroupMenu() {
    Menu() {
      MenuItem({
        content: '不分组',
        labelInfo: this.groupMode === 0 ? '✓' : ''
      })
        .onClick(() => {
          if (this.groupMode !== 0) {
            this.groupMode = 0;
            this.rebuild();
          }
        });
      MenuItem({
        content: '按入藏年份',
        labelInfo: this.groupMode === 1 ? '✓' : ''
      })
        .onClick(() => {
          if (this.groupMode !== 1) {
            this.groupMode = 1;
            this.rebuild();
          }
        });
      MenuItem({
        content: '按器型',
        labelInfo: this.groupMode === 2 ? '✓' : ''
      })
        .onClick(() => {
          if (this.groupMode !== 2) {
            this.groupMode = 2;
            this.rebuild();
          }
        });
      MenuItem({
        content: '按泥料',
        labelInfo: this.groupMode === 3 ? '✓' : ''
      })
        .onClick(() => {
          if (this.groupMode !== 3) {
            this.groupMode = 3;
            this.rebuild();
          }
        });
      MenuItem({
        content: '按作者',
        labelInfo: this.groupMode === 4 ? '✓' : ''
      })
        .onClick(() => {
          if (this.groupMode !== 4) {
            this.groupMode = 4;
            this.rebuild();
          }
        });
    }
  }

  @Builder
  SortChip(label: string, mode: number) {
    Text(label)
      .fontSize(HuJiSize.FONT_CAPTION)
      .fontColor(this.sortMode === mode ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .borderRadius(14)
      .backgroundColor(this.sortMode === mode ? '#33B8743D' : '#00000000')
      .margin({ right: 6 })
      .onClick(() => {
        this.sortMode = mode;
        this.rebuild();
      });
  }

  @Builder
  GridBlock(pots: Pot[]) {
    Grid() {
      ForEach(pots, (pot: Pot) => {
        GridItem() {
          this.PotCard(pot);
        }
      }, (pot: Pot) => pot.id);
    }
    .columnsTemplate('1fr 1fr')
    .columnsGap(HuJiSize.SPACE_L)
    .rowsGap(HuJiSize.SPACE_L)
    .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL })
    .width('100%');
  }

  @Builder
  ListBlock(pots: Pot[]) {
    Column() {
      ForEach(pots, (pot: Pot) => {
        this.PotRow(pot);
      }, (pot: Pot) => pot.id);
    }
    .width('100%')
    .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL });
  }

  /**
   * 木纹陈列柜隔板 — 标题(烫金)+ 数量 + 木纹横线 + 阴影
   * 与"壶柜"品牌名呼应,呈现"逐层陈列"的视觉隐喻
   */
  @Builder
  ShelfDivider(title: string, count: number) {
    Column() {
      // 上方标题行
      Row() {
        Text('◆')
          .fontSize(8)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.7)
          .margin({ right: 8 });
        Text(title)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .letterSpacing(2);
        Blank().layoutWeight(1);
        Text(`${count} 把`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .letterSpacing(1);
      }
      .width('100%')
      .padding({
        left: HuJiSize.SPACE_XL,
        right: HuJiSize.SPACE_XL,
        bottom: 8
      });

      // 木纹隔板(5 段渐变模拟木纹反光)
      Row()
        .width('100%')
        .height(4)
        .linearGradient({
          angle: 90,
          colors: [
            ['#1A0E08', 0],
            ['#3A2410', 0.15],
            ['#8C5A2E', 0.5],
            ['#5C3220', 0.85],
            ['#1A0E08', 1]
          ]
        });

      // 隔板下方阴影投射
      Row()
        .width('100%')
        .height(6)
        .linearGradient({
          angle: 180,
          colors: [['#00000080', 0], ['#00000000', 1]]
        });
    }
    .width('100%')
    .margin({ top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_M });
  }

  @Builder
  PotCard(pot: Pot) {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        PotCoverPlaceholder({
          name: pot.name,
          shape: pot.shape,
          clay: pot.clay,
          coverPath: pot.coverPath,
          coverHeight: 160,
          radius: HuJiSize.RADIUS_L
        });
        // 左上:未养护警示
        if (!RecordRepository.getInstance().hasTodayRecordOfPot(pot.id)
          && RecordRepository.getInstance().latestTsOfPot(pot.id) > 0
          && HuJiUtils.daysBetween(RecordRepository.getInstance().latestTsOfPot(pot.id), Date.now()) >= 3) {
          Text(`${HuJiUtils.daysBetween(RecordRepository.getInstance().latestTsOfPot(pot.id), Date.now())} 天未养`)
            .fontSize(9)
            .fontColor(HuJiColor.WARNING)
            .backgroundColor('#CC000000')
            .borderRadius(8)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .margin({ top: 8, left: 8 });
        }
        // 右上:置顶星
        if (pot.pinned) {
          Text('★')
            .fontSize(14)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .padding(8)
            .position({ x: '88%', y: 0 });
        }
      }
      .width('100%');

      Column() {
        Text(pot.name)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis });

        Text((pot.shape || '—') + ' · ' + (pot.clay || '—'))
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .maxLines(1)
          .margin({ top: 4 });

        if (pot.registrationNumber) {
          Text(pot.registrationNumber)
            .fontSize(9)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.7)
            .letterSpacing(0.5)
            .margin({ top: 4 });
        }

        Row() {
          Text(`${RecordRepository.getInstance().countByPot(pot.id)} 次养护`)
            .fontSize(10)
            .fontColor(HuJiColor.BRAND_ACCENT);
          Blank().layoutWeight(1);
          if (RecordRepository.getInstance().hasTodayRecordOfPot(pot.id)) {
            Text('今日 ✓')
              .fontSize(10)
              .fontColor(HuJiColor.SUCCESS);
          }
        }
        .width('100%')
        .margin({ top: 8 });
      }
      .alignItems(HorizontalAlign.Start)
      .padding({
        top: HuJiSize.SPACE_M,
        left: HuJiSize.SPACE_S,
        right: HuJiSize.SPACE_S,
        bottom: HuJiSize.SPACE_M
      });
    }
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .clip(true)
    .border(RecordRepository.getInstance().hasTodayRecordOfPot(pot.id)
      ? { width: 1.5, color: HuJiColor.BRAND_ACCENT }
      : { width: 0, color: '#00000000' })
    .onClick(() => {
      router.pushUrl({ url: HuJiConst.ROUTE_DETAIL, params: { potId: pot.id } });
    })
    .gesture(
      LongPressGesture({ repeat: false })
        .onAction(() => {
          this.showActionSheet(pot);
        })
    );
  }

  @Builder
  PotRow(pot: Pot) {
    Row() {
      PotCoverPlaceholder({
        name: pot.name,
        shape: pot.shape,
        clay: pot.clay,
        coverPath: pot.coverPath,
        coverHeight: 80,
        radius: HuJiSize.RADIUS_M
      })
        .width(80);

      Column() {
        Row() {
          Text(pot.name)
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis });
          if (pot.pinned) {
            Text('★')
              .fontSize(12)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .margin({ left: 4 });
          }
        }
        .width('100%');

        Text((pot.shape || '—') + ' · ' + (pot.clay || '—') + (pot.author ? ' · ' + pot.author : ''))
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .maxLines(1)
          .margin({ top: 4 });

        if (pot.registrationNumber) {
          Text(pot.registrationNumber)
            .fontSize(9)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.7)
            .letterSpacing(0.5)
            .margin({ top: 4 });
        }

        Row() {
          Text((pot.capacityMl > 0 ? pot.capacityMl + ' ml · ' : '')
            + '相伴 ' + (HuJiUtils.daysBetween(pot.createdAt, Date.now()) + 1) + ' 天 · '
            + RecordRepository.getInstance().countByPot(pot.id) + ' 次')
            .fontSize(10)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .opacity(0.8)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis });
          if (RecordRepository.getInstance().hasTodayRecordOfPot(pot.id)) {
            Text('今日 ✓')
              .fontSize(10)
              .fontColor(HuJiColor.SUCCESS);
          } else if (RecordRepository.getInstance().latestTsOfPot(pot.id) > 0
            && HuJiUtils.daysBetween(RecordRepository.getInstance().latestTsOfPot(pot.id), Date.now()) >= 3) {
            Text(HuJiUtils.daysBetween(RecordRepository.getInstance().latestTsOfPot(pot.id), Date.now()) + ' 天未养')
              .fontSize(10)
              .fontColor(HuJiColor.WARNING);
          }
        }
        .width('100%')
        .margin({ top: 6 });
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .padding({ left: HuJiSize.SPACE_M });
    }
    .width('100%')
    .padding(HuJiSize.SPACE_M)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ bottom: HuJiSize.SPACE_M })
    .border(RecordRepository.getInstance().hasTodayRecordOfPot(pot.id)
      ? { width: 1, color: HuJiColor.BRAND_ACCENT }
      : { width: 0, color: '#00000000' })
    .onClick(() => {
      router.pushUrl({ url: HuJiConst.ROUTE_DETAIL, params: { potId: pot.id } });
    })
    .gesture(
      LongPressGesture({ repeat: false })
        .onAction(() => {
          this.showActionSheet(pot);
        })
    );
  }

  @Builder
  FilterSheet() {
    Column() {
      Row() {
        Text('筛选')
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .layoutWeight(1);
        Text('清空')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .onClick(() => {
            this.filterShapes = [];
            this.filterClays = [];
            this.rebuild();
          });
        Text('完成')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .padding({ left: 12, right: 4, top: 6, bottom: 6 })
          .onClick(() => {
            this.showFilterSheet = false;
          });
      }
      .width('100%')
      .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });

      Scroll() {
        Column() {
          Text('器型')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .margin({ top: HuJiSize.SPACE_S, bottom: HuJiSize.SPACE_S });
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(POT_SHAPES, (opt: string) => {
              Text(opt)
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(this.filterShapes.indexOf(opt) >= 0 ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_SECONDARY)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .borderRadius(14)
                .backgroundColor(this.filterShapes.indexOf(opt) >= 0 ? '#33B8743D' : HuJiColor.SURFACE_ELEVATED)
                .border(this.filterShapes.indexOf(opt) >= 0
                  ? { width: 0.5, color: HuJiColor.BRAND_ACCENT }
                  : { width: 0, color: '#00000000' })
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.filterShapes = this.toggleInList(this.filterShapes, opt);
                  this.rebuild();
                });
            }, (opt: string) => 'sh_' + opt);
          }
          .width('100%');

          Text('泥料')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .margin({ top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_S });
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(POT_CLAYS, (opt: string) => {
              Text(opt)
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(this.filterClays.indexOf(opt) >= 0 ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_SECONDARY)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .borderRadius(14)
                .backgroundColor(this.filterClays.indexOf(opt) >= 0 ? '#33B8743D' : HuJiColor.SURFACE_ELEVATED)
                .border(this.filterClays.indexOf(opt) >= 0
                  ? { width: 0.5, color: HuJiColor.BRAND_ACCENT }
                  : { width: 0, color: '#00000000' })
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.filterClays = this.toggleInList(this.filterClays, opt);
                  this.rebuild();
                });
            }, (opt: string) => 'cl_' + opt);
          }
          .width('100%');

          Row().height(40);
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%');
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off);
    }
    .width('100%')
    .height('100%')
    .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL })
    .backgroundColor(HuJiColor.SURFACE);
  }

  private showActionSheet(pot: Pot): void {
    promptAction.showActionMenu({
      title: pot.name,
      buttons: [
        { text: pot.pinned ? '取消置顶' : '置顶', color: HuJiColor.TEXT_PRIMARY },
        { text: '编辑', color: HuJiColor.TEXT_PRIMARY },
        { text: '删除', color: HuJiColor.ERROR }
      ]
    }).then(async (result) => {
      if (result.index === 0) {
        await PotRepository.getInstance().togglePin(pot.id);
        this.refresh();                      // 本地立即刷新
        this.notifyOtherPages();             // 通知首页/我的页
      } else if (result.index === 1) {
        router.pushUrl({ url: HuJiConst.ROUTE_ADD_POT, params: { potId: pot.id } });
      } else if (result.index === 2) {
        await PotRepository.getInstance().remove(pot.id);
        await RecordRepository.getInstance().removeByPot(pot.id);
        this.refresh();                      // 本地立即刷新
        this.notifyOtherPages();             // 通知首页/我的页
        promptAction.showToast({ message: '已删除' });
      }
    }).catch((_e: Error) => {});
  }

  /** 通知其他页(首页/我的页)统计跟进 — 不依赖此为本地刷新 */
  private notifyOtherPages(): void {
    const key = (AppStorage.get<number>('globalRefreshKey') ?? 0) + 1;
    AppStorage.setOrCreate('globalRefreshKey', key);
  }
}
