import { router, promptAction } from '@kit.ArkUI';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';
import { DeepLink } from '../common/DeepLink';
import { Pot } from '../model/Pot';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { UserService } from '../service/UserService';
import { HuJiStorage } from '../service/Storage';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';
import { StatBlock } from '../components/StatBlock';
import { HeatMap } from '../components/HeatMap';
import { SectionHeader } from '../components/SectionHeader';
import { EmptyState } from '../components/EmptyState';

@Component
export struct HomePage {
  onSwitchTab?: (index: number) => void;
  @StorageLink('globalRefreshKey') @Watch('onRefreshKeyChange') refreshKey: number = 0;
  @State pots: Pot[] = [];
  @State currentPot: Pot | null = null;
  @State streak: number = 0;
  @State totalRecords: number = 0;
  @State todayChecked: boolean = false;
  @State weekMatrix: number[] = [];
  @State greeting: string = '';
  @State recentNote: string = '';

  aboutToAppear(): void {
    this.refresh();
  }

  onRefreshKeyChange(): void {
    this.refresh();
  }

  private refresh(): void {
    this.pots = PotRepository.getInstance().list();
    // 优先读持久化的当前壶 id,若不存在(已被删除或首次进入)回退到第一把
    const savedId = HuJiStorage.getInstance().getString(HuJiConst.KEY_CURRENT_POT_ID, '');
    const saved = savedId ? this.pots.find(p => p.id === savedId) : undefined;
    this.currentPot = saved ?? (this.pots.length > 0 ? this.pots[0] : null);
    this.streak = RecordRepository.getInstance().computeStreak();
    this.totalRecords = RecordRepository.getInstance().countAll();
    this.todayChecked = this.currentPot
      ? RecordRepository.getInstance().hasTodayRecordOfPot(this.currentPot.id)
      : false;
    this.weekMatrix = RecordRepository.getInstance().recentDayMatrix(14);
    this.greeting = this.computeGreeting();
    UserService.getInstance().refreshStats();
    const recents = RecordRepository.getInstance().listAll();
    this.recentNote = recents.length > 0 && recents[0].note
      ? recents[0].note
      : '今日宜煮水,听雨,养壶。';
  }

  private computeGreeting(): string {
    const h = new Date().getHours();
    if (h < 6) return '夜深了,慢些喝';
    if (h < 11) return '晨起一壶,正好';
    if (h < 14) return '午后一盏,清心';
    if (h < 18) return '下午茶时,惬意';
    return '夜来听雨,品壶';
  }

  build() {
    Column() {
      // 顶部状态栏占位
      Row().height(44);

      Scroll() {
        Column() {
          // 顶部问候
          this.GreetingBar();

          // 多壶切换条(仅当壶数 > 1 时显示)
          if (this.pots.length > 1) {
            this.PotSelector();
          }

          // 当前壶大卡片
          if (this.currentPot) {
            this.CurrentPotHero();
          } else {
            EmptyState({
              title: '还没有壶',
              subtitle: '添加你的第一把紫砂,开启养壶之旅',
              actionText: '+ 添加新壶',
              onAction: () => {
                router.pushUrl({ url: HuJiConst.ROUTE_ADD_POT });
              }
            });
          }

          // 统计区
          this.StatsRow();

          // 本周打卡
          this.WeekHeatMap();

          // 心境/笔记
          this.LatestNoteCard();

          // 快捷操作
          this.QuickActions();

          // 底部留白
          Row().height(120);
        }
        .width('100%')
        .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL });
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
  GreetingBar() {
    Row() {
      Column() {
        Text(this.greeting)
          .fontSize(HuJiSize.FONT_TITLE_M)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(HuJiUtils.formatDateDot(Date.now()) + ' · ' + this.weekday())
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      // 扫码入口
      Text('⌗')
        .fontSize(22)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .padding(HuJiSize.SPACE_S)
        .onClick(() => {
          this.openScanner();
        });

      // 设置入口
      Text('⚙')
        .fontSize(22)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .padding(HuJiSize.SPACE_S)
        .onClick(() => {
          router.pushUrl({ url: HuJiConst.ROUTE_SETTINGS });
        });
    }
    .width('100%')
    .padding({ top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_L });
  }

  /** 打开系统扫码；识别到 huji:// 深链则跳 PotDetailPage */
  private openScanner(): void {
    const options: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.QR_CODE],
      enableMultiMode: false,
      enableAlbum: true,
    };
    try {
      scanBarcode.startScanForResult(getContext(this), options)
        .then((result: scanBarcode.ScanResult) => {
          const text = result?.originalValue || '';
          this.handleScanText(text);
        })
        .catch((e: BusinessError) => {
          // 用户取消时 code 常为 1000500001 之类，忽略
          if (e && e.code !== 1000500001) {
            promptAction.showToast({ message: `扫码失败(${e.code})` });
          }
        });
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: `无法启动扫码：${err?.message || '未知错误'}` });
    }
  }

  private handleScanText(text: string): void {
    if (!text) return;
    if (!DeepLink.isHujiLink(text)) {
      promptAction.showToast({ message: '非壶记证书二维码' });
      return;
    }
    const potId = DeepLink.resolvePotId(text);
    if (potId) {
      router.pushUrl({ url: HuJiConst.ROUTE_DETAIL, params: { potId } });
      return;
    }
    const q = DeepLink.parseQuery(text);
    const name = q['n'] || '';
    promptAction.showToast({
      message: name ? `未在本机找到此壶：${name}` : '未在本机找到此壶',
      duration: 2500,
    });
  }

  private weekday(): string {
    const w = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
    return w[new Date().getDay()];
  }

  private selectPot(pot: Pot): void {
    if (this.currentPot?.id === pot.id) return;
    this.currentPot = pot;
    this.todayChecked = RecordRepository.getInstance().hasTodayRecordOfPot(pot.id);
    HuJiStorage.getInstance().setString(HuJiConst.KEY_CURRENT_POT_ID, pot.id);
  }

  @Builder
  PotSelector() {
    Scroll() {
      Row() {
        ForEach(this.pots, (pot: Pot) => {
          Column() {
            Column() {
              Text(pot.name.substring(0, 1))
                .fontSize(HuJiSize.FONT_BODY_L)
                .fontWeight(HuJiFont.WEIGHT_BOLD)
                .fontColor(this.currentPot?.id === pot.id ? HuJiColor.TEXT_PRIMARY : HuJiColor.TEXT_SECONDARY);
            }
            .width(48)
            .height(48)
            .borderRadius(24)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .backgroundColor(this.currentPot?.id === pot.id ? HuJiColor.BRAND_PRIMARY : HuJiColor.SURFACE)
            .borderWidth(this.currentPot?.id === pot.id ? 2 : 0)
            .borderColor(HuJiColor.BRAND_ACCENT);

            Text(pot.name)
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(this.currentPot?.id === pot.id ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
              .margin({ top: 6 })
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width(56)
              .textAlign(TextAlign.Center);
          }
          .alignItems(HorizontalAlign.Center)
          .margin({ right: HuJiSize.SPACE_M })
          .onClick(() => this.selectPot(pot));
        }, (pot: Pot) => pot.id);
      }
      .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_S });
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%');
  }

  @Builder
  CurrentPotHero() {
    Stack({ alignContent: Alignment.BottomStart }) {
      PotCoverPlaceholder({
        name: this.currentPot!.name,
        shape: this.currentPot!.shape,
        clay: this.currentPot!.clay,
        coverPath: this.currentPot!.coverPath,
        coverHeight: 280,
        radius: HuJiSize.RADIUS_XL,
        showLabel: true
      });

      // 渐变遮罩
      Column()
        .width('100%')
        .height(140)
        .borderRadius({
          bottomLeft: HuJiSize.RADIUS_XL,
          bottomRight: HuJiSize.RADIUS_XL
        })
        .linearGradient({
          angle: 180,
          colors: [['#00000000', 0], ['#000000CC', 1]]
        });

      // 信息
      Column() {
        Row() {
          Text(this.currentPot!.name)
            .fontSize(HuJiSize.FONT_TITLE_L)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .layoutWeight(1);
          if (this.todayChecked) {
            Row() {
              Text('✓ 今日已打卡')
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(HuJiColor.SUCCESS);
            }
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .backgroundColor('#1A7FA666')
            .borderRadius(12);
          }
        }
        .width('100%');

        Text(this.currentPot!.shape + ' · ' + this.currentPot!.clay + (this.currentPot!.author ? ' · ' + this.currentPot!.author : ''))
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .margin({ top: 4 });

        // 主 CTA 按钮
        Row() {
          Text(this.todayChecked ? '今日已养壶 · 查看详情' : '为它拍一张今日的样子')
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY);
          Text(' ›')
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontColor(HuJiColor.TEXT_PRIMARY);
        }
        .width('100%')
        .height(48)
        .justifyContent(FlexAlign.Center)
        .borderRadius(HuJiSize.RADIUS_M)
        .backgroundColor(this.todayChecked ? '#33D4AF7A' : HuJiColor.BRAND_PRIMARY)
        .margin({ top: HuJiSize.SPACE_L })
        .onClick(() => {
          if (this.todayChecked) {
            router.pushUrl({ url: HuJiConst.ROUTE_DETAIL, params: { potId: this.currentPot!.id } });
          } else {
            router.pushUrl({ url: HuJiConst.ROUTE_CHECKIN, params: { potId: this.currentPot!.id } });
          }
        });
      }
      .padding(HuJiSize.SPACE_L)
      .width('100%');
    }
    .width('100%')
    .margin({ top: HuJiSize.SPACE_S })
    .onClick(() => {
      router.pushUrl({ url: HuJiConst.ROUTE_DETAIL, params: { potId: this.currentPot!.id } });
    });
  }

  @Builder
  StatsRow() {
    Row() {
      StatBlock({ value: this.streak.toString(), unit: '天', label: '连续打卡', accent: true });
      Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
      StatBlock({ value: this.pots.length.toString(), unit: '把', label: '我的壶藏' });
      Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
      StatBlock({ value: this.totalRecords.toString(), unit: '次', label: '累计打卡' });
    }
    .width('100%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_L })
    .justifyContent(FlexAlign.SpaceAround);
  }

  @Builder
  WeekHeatMap() {
    Column() {
      SectionHeader({ title: '近 14 天养壶', subtitle: '每日打卡热力' });
      Row() {
        HeatMap({ matrix: this.weekMatrix, cellSize: 18 });
      }
      .width('100%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L);
    }
  }

  @Builder
  LatestNoteCard() {
    Column() {
      SectionHeader({ title: '今日心境' });
      Column() {
        Text('「')
          .fontSize(36)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.5);
        Text(this.recentNote)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .lineHeight(26)
          .margin({ top: -8 });
        Text('」')
          .fontSize(36)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.5)
          .alignSelf(ItemAlign.End);
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L);
    }
  }

  @Builder
  QuickActions() {
    Column() {
      SectionHeader({ title: '更多' });
      Row() {
        this.QuickItem('☷', '壶柜', () => {
          if (this.onSwitchTab) {
            this.onSwitchTab(1);
          }
        });
        this.QuickItem('+', '添加壶', () => {
          router.pushUrl({ url: HuJiConst.ROUTE_ADD_POT });
        });
        this.QuickItem('◈', '器型', () => {
          router.pushUrl({ url: HuJiConst.ROUTE_SHAPE_WIKI });
        });
        this.QuickItem('☵', '泥料', () => {
          router.pushUrl({ url: HuJiConst.ROUTE_CLAY_WIKI });
        });
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceAround);
    }
  }

  @Builder
  QuickItem(icon: string, label: string, onTap: () => void) {
    Column() {
      Column() {
        Text(icon)
          .fontSize(24)
          .fontColor(HuJiColor.BRAND_ACCENT);
      }
      .width(56)
      .height(56)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .borderRadius(HuJiSize.RADIUS_M)
      .backgroundColor(HuJiColor.SURFACE);

      Text(label)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .margin({ top: 8 });
    }
    .alignItems(HorizontalAlign.Center)
    .onClick(() => onTap());
  }
}
