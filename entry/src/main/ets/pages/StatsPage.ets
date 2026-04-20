import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiUtils } from '../common/Utils';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { StatBlock } from '../components/StatBlock';
import { Pot } from '../model/Pot';
import { PotRecord } from '../model/Record';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { UserService } from '../service/UserService';
import { VipGuard } from '../service/VipGuard';

interface BarItem {
  label: string;
  value: number;
}

interface PotRank {
  id: string;
  name: string;
  count: number;
  days: number;
}

@Entry
@Component
struct StatsPage {
  @State pots: Pot[] = [];
  @State records: PotRecord[] = [];
  @State byShape: BarItem[] = [];
  @State byClay: BarItem[] = [];
  @State byMonth: BarItem[] = [];
  @State ranking: PotRank[] = [];
  @State maxBarValue: number = 1;

  aboutToAppear(): void {
    this.compute();
  }

  private compute(): void {
    this.pots = PotRepository.getInstance().list();
    this.records = RecordRepository.getInstance().listAll();

    // 器型分布
    const sm: Map<string, number> = new Map();
    for (const p of this.pots) {
      const k = p.shape || '其他';
      sm.set(k, (sm.get(k) ?? 0) + 1);
    }
    this.byShape = Array.from(sm.entries())
      .map(e => { const b: BarItem = { label: e[0], value: e[1] }; return b; })
      .sort((a, b) => b.value - a.value)
      .slice(0, 8);

    // 泥料分布
    const cm: Map<string, number> = new Map();
    for (const p of this.pots) {
      const k = p.clay || '其他';
      cm.set(k, (cm.get(k) ?? 0) + 1);
    }
    this.byClay = Array.from(cm.entries())
      .map(e => { const b: BarItem = { label: e[0], value: e[1] }; return b; })
      .sort((a, b) => b.value - a.value)
      .slice(0, 8);

    // 月度打卡(最近 6 个月)
    const mm: Map<string, number> = new Map();
    const now = new Date();
    for (let i = 5; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      const key = `${d.getMonth() + 1}月`;
      mm.set(key, 0);
    }
    for (const r of this.records) {
      const d = new Date(r.createdAt);
      const diff = (now.getFullYear() - d.getFullYear()) * 12 + (now.getMonth() - d.getMonth());
      if (diff < 6 && diff >= 0) {
        const key = `${d.getMonth() + 1}月`;
        mm.set(key, (mm.get(key) ?? 0) + 1);
      }
    }
    this.byMonth = Array.from(mm.entries()).map(e => {
      const b: BarItem = { label: e[0], value: e[1] };
      return b;
    });

    // 包浆排行
    const ranks: PotRank[] = [];
    for (const p of this.pots) {
      const cnt = RecordRepository.getInstance().countByPot(p.id);
      const recs = RecordRepository.getInstance().listByPot(p.id);
      let days = 0;
      if (recs.length > 0) {
        days = HuJiUtils.daysBetween(recs[recs.length - 1].createdAt, Date.now()) + 1;
      }
      ranks.push({ id: p.id, name: p.name, count: cnt, days: days });
    }
    this.ranking = ranks.sort((a, b) => b.count - a.count).slice(0, 5);

    // 计算最大柱值
    let mv = 1;
    for (const b of this.byShape) if (b.value > mv) mv = b.value;
    for (const b of this.byClay) if (b.value > mv) mv = b.value;
    for (const b of this.byMonth) if (b.value > mv) mv = b.value;
    this.maxBarValue = mv;
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '高级统计' });

      Scroll() {
        Column() {
          // 顶部总览
          this.OverviewCard();

          // 月度趋势
          this.SectionTitle('近 6 个月养壶趋势');
          this.BarChart(this.byMonth);

          // 器型分布
          this.SectionTitle('我的器型偏好');
          this.BarChart(this.byShape);

          // 泥料分布
          this.SectionTitle('我的泥料偏好');
          this.BarChart(this.byClay);

          // 包浆排行
          this.SectionTitle('养护最勤排行 TOP 5');
          this.RankingList();

          // VIP 提示(非会员)
          if (!VipGuard.FREE_PROMOTION && !UserService.getInstance().isVip()) {
            this.VipHint();
          }

          Row().height(80);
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
  OverviewCard() {
    Row() {
      StatBlock({ value: this.pots.length.toString(), unit: '把', label: '收藏', accent: true });
      Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
      StatBlock({ value: this.records.length.toString(), unit: '次', label: '养护' });
      Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
      StatBlock({ value: this.totalDays().toString(), unit: '天', label: '相伴时光' });
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L })
    .justifyContent(FlexAlign.SpaceAround);
  }

  private totalDays(): number {
    if (this.pots.length === 0) return 0;
    let earliest = Date.now();
    for (const p of this.pots) {
      if (p.createdAt < earliest) earliest = p.createdAt;
    }
    return HuJiUtils.daysBetween(earliest, Date.now()) + 1;
  }

  @Builder
  SectionTitle(title: string) {
    Row() {
      Text(title)
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY);
    }
    .width('92%')
    .padding({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M })
    .alignSelf(ItemAlign.Center);
  }

  @Builder
  BarChart(data: BarItem[]) {
    Column() {
      if (data.length === 0) {
        Text('暂无数据')
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .padding(HuJiSize.SPACE_L);
      } else {
        ForEach(data, (item: BarItem) => {
          this.BarRow(item);
        }, (item: BarItem) => 'b-' + item.label);
      }
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center);
  }

  @Builder
  BarRow(item: BarItem) {
    Row() {
      Text(item.label)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .width(60)
        .textAlign(TextAlign.End);

      Stack({ alignContent: Alignment.Start }) {
        // 背景轨道
        Column()
          .width('100%')
          .height(20)
          .borderRadius(10)
          .backgroundColor(HuJiColor.SURFACE_ELEVATED);
        // 实际柱
        Column()
          .width(`${(item.value / this.maxBarValue * 100).toFixed(0)}%`)
          .height(20)
          .borderRadius(10)
          .linearGradient({
            angle: 90,
            colors: [['#B8743D', 0], ['#D4AF7A', 1]]
          });
      }
      .layoutWeight(1)
      .margin({ left: HuJiSize.SPACE_M, right: HuJiSize.SPACE_M });

      Text(item.value.toString())
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .width(30)
        .textAlign(TextAlign.End);
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 });
  }

  @Builder
  RankingList() {
    Column() {
      if (this.ranking.length === 0) {
        Text('暂无数据')
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .padding(HuJiSize.SPACE_L);
      } else {
        ForEach(this.ranking, (rank: PotRank, idx: number) => {
          this.RankRow(rank, idx);
        }, (item: PotRank) => 'r-' + item.id);
      }
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center);
  }

  @Builder
  RankRow(rank: PotRank, idx: number) {
    Row() {
      // 序号
      Text((idx + 1).toString())
        .fontSize(20)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(idx < 3 ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
        .width(32);
      // 壶名
      Column() {
        Text(rank.name)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(`相伴 ${rank.days} 天`)
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 2 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);
      // 次数
      Text(`${rank.count} 次`)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD);
    }
    .width('100%')
    .padding({ top: HuJiSize.SPACE_S, bottom: HuJiSize.SPACE_S });
  }

  @Builder
  VipHint() {
    Row() {
      Text('✦')
        .fontSize(16)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .margin({ right: 8 });
      Text('开通会员解锁更深度的数据分析(年度报告、藏品估值等)')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1);
      Text('开通 ›')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.BRAND_ACCENT);
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor('#33B8743D')
    .borderRadius(HuJiSize.RADIUS_M)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L })
    .onClick(() => {
      router.pushUrl({ url: 'pages/MembershipPage' });
    });
  }
}
