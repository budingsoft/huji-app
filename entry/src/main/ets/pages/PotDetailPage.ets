import { router, promptAction } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';
import { Pot } from '../model/Pot';
import { PotRecord } from '../model/Record';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';
import { StatBlock } from '../components/StatBlock';
import { SectionHeader } from '../components/SectionHeader';
import { EmptyState } from '../components/EmptyState';

@Entry
@Component
struct PotDetailPage {
  @State potId: string = '';
  @State records: PotRecord[] = [];
  @State refreshCount: number = 0;
  @State daysSinceFirst: number = 0;
  @State hasPot: boolean = false;
  @State potName: string = '';
  @State potShape: string = '';
  @State potClay: string = '';
  @State potCoverPath: string = '';
  @State potAuthor: string = '';
  @State potCapacityMl: number = 0;
  @State potPurchaseDate: number = 0;
  @State potPurchasePrice: number = 0;
  @State potSource: string = '';
  @State potNote: string = '';
  @State potRegNumber: string = '';
  @State potRegCode: string = '';

  // 电影感入场动画状态
  @State heroOpacity: number = 0;
  @State heroOffsetY: number = 140;       // 主图入场距离加大
  @State heroScale: number = 1.22;        // 主图从放大状态收缩(镜头拉近)
  @State heroBlur: number = 24;           // 主图从模糊到对焦,相机 focus pull
  @State nameOpacity: number = 0;
  @State nameOffsetY: number = -40;       // 壶名自顶部更远处落入
  @State nameScale: number = 1.15;        // 壶名入场缩放(焦点拉近)
  @State nameBlur: number = 12;           // 壶名也 focus pull
  @State subtitleOpacity: number = 0;     // 副标题独立
  @State lineWidth: number = 0;           // 金线从 0 展开到 28
  @State regBadgeOpacity: number = 0;     // 编号徽章
  @State contentOpacity: number = 0;
  @State contentOffsetY: number = 30;
  @State vignetteOpacity: number = 1;     // 电影暗角,慢慢散去
  @State stageOpacity: number = 1;        // "未开场"品牌压暗层,深褐色非纯黑
  // 厂标式 splash title card
  @State splashOpacity: number = 0;
  @State splashScale: number = 0.94;
  @State splashLineWidth: number = 0;
  @State splashOrnamentOpacity: number = 0;
  private introPlayed: boolean = false;

  // 时间线视图模式:0=手卷 1=时间轴
  @State timelineMode: number = 0;

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    this.potId = params?.potId ?? '';
    this.refresh();
    this.playIntro();
  }

  onPageShow(): void {
    this.refresh();
  }

  private playIntro(): void {
    if (this.introPlayed) return;
    this.introPlayed = true;
    // 延迟 1 帧触发,确保起始态先渲染成第 0 帧
    setTimeout(() => {
      // ========== 序幕 · Splash 厂标式字幕卡 ==========
      // [0-200ms] 上下小菱形 ◆ 先浮现
      animateTo({
        duration: 500,
        curve: Curve.EaseOut,
        delay: 0
      }, () => {
        this.splashOrnamentOpacity = 1;
      });

      // [100-800ms] 烫金线从 0 展开到 80
      animateTo({
        duration: 700,
        curve: Curve.FastOutSlowIn,
        delay: 100
      }, () => {
        this.splashLineWidth = 80;
      });

      // [300-1200ms] 壶名大字从 scale 0.94 落位,焦点拉近
      animateTo({
        duration: 900,
        curve: Curve.FastOutSlowIn,
        delay: 300
      }, () => {
        this.splashOpacity = 1;
        this.splashScale = 1.0;
      });

      // [1200-2000ms] 戏剧性停顿,让观众读完品牌字幕
      // (无动画,靠延迟自然维持)

      // [2000-2700ms] Splash 字幕卡淡出,同时轻微放大(镜头"穿过"字幕)
      animateTo({
        duration: 700,
        curve: Curve.EaseInOut,
        delay: 2000
      }, () => {
        this.splashScale = 1.12;
        this.splashOpacity = 0;
        this.splashOrnamentOpacity = 0;
      });

      // [2100-2900ms] 舞台压暗层抬起,揭幕
      animateTo({
        duration: 800,
        curve: Curve.FastOutSlowIn,
        delay: 2100
      }, () => {
        this.stageOpacity = 0;
      });

      // ========== 正片 · Hero 镜头对焦 ==========
      // [2000-3500ms] 主图从模糊 + 放大 + 下沉同步拉近对焦
      // 和 splash fade-out 有 500ms 重叠,过渡无缝
      animateTo({
        duration: 1500,
        curve: Curve.FastOutSlowIn,
        delay: 2000
      }, () => {
        this.heroOpacity = 1;
        this.heroOffsetY = 0;
        this.heroScale = 1.0;
        this.heroBlur = 0;
      });

      // [2400-2800ms] 烫金短线从 0 展开
      animateTo({
        duration: 400,
        curve: Curve.FastOutSlowIn,
        delay: 2400
      }, () => {
        this.lineWidth = 28;
      });

      // [2500-3400ms] 壶名焦点拉近 + 模糊散去
      animateTo({
        duration: 900,
        curve: Curve.FastOutSlowIn,
        delay: 2500
      }, () => {
        this.nameOpacity = 1;
        this.nameOffsetY = 0;
        this.nameScale = 1.0;
        this.nameBlur = 0;
      });

      // [3000-3400ms] 入库编号徽章轻浮
      animateTo({
        duration: 400,
        curve: Curve.EaseOut,
        delay: 3000
      }, () => {
        this.regBadgeOpacity = 1;
      });

      // [3200-3700ms] 副标题淡入
      animateTo({
        duration: 500,
        curve: Curve.EaseOut,
        delay: 3200
      }, () => {
        this.subtitleOpacity = 1;
      });

      // [3400-4200ms] 正文揭幕
      animateTo({
        duration: 800,
        curve: Curve.FastOutSlowIn,
        delay: 3400
      }, () => {
        this.contentOpacity = 1;
        this.contentOffsetY = 0;
      });

      // [3800-4800ms] 电影暗角最后散去
      animateTo({
        duration: 1000,
        curve: Curve.EaseInOut,
        delay: 3800
      }, () => {
        this.vignetteOpacity = 0;
      });
    }, 16);
  }

  private refresh(): void {
    if (!this.potId) return;
    const found = PotRepository.getInstance().findById(this.potId);
    if (found) {
      this.hasPot = true;
      this.potName = found.name;
      this.potShape = found.shape;
      this.potClay = found.clay;
      this.potCoverPath = found.coverPath;
      this.potAuthor = found.author;
      this.potCapacityMl = found.capacityMl;
      this.potPurchaseDate = found.purchaseDate;
      this.potPurchasePrice = found.purchasePrice;
      this.potSource = found.source;
      this.potNote = found.note;
      this.potRegNumber = found.registrationNumber;
      this.potRegCode = found.registryCode;
    } else {
      this.hasPot = false;
    }
    this.refreshCount++;
    this.records = RecordRepository.getInstance().listByPot(this.potId).map(r => PotRecord.assign(r));
    if (this.records.length > 0) {
      const earliest = this.records[this.records.length - 1].createdAt;
      this.daysSinceFirst = HuJiUtils.daysBetween(earliest, Date.now()) + 1;
    } else if (found) {
      this.daysSinceFirst = HuJiUtils.daysBetween(found.createdAt, Date.now()) + 1;
    }
  }

  private computePolish(): string {
    const a = Math.min(this.records.length * 2, 60);
    const b = Math.min(this.daysSinceFirst, 40);
    return Math.min(a + b, 100).toString();
  }

  private showRecordMenu(rec: PotRecord): void {
    promptAction.showActionMenu({
      title: HuJiUtils.formatDateDot(rec.createdAt) + ' 的记录',
      buttons: [
        { text: '编辑', color: HuJiColor.TEXT_PRIMARY },
        { text: '删除', color: HuJiColor.ERROR }
      ]
    }).then(async (result) => {
      if (result.index === 0) {
        router.pushUrl({
          url: HuJiConst.ROUTE_CHECKIN,
          params: { potId: this.potId, recordId: rec.id }
        });
      } else if (result.index === 1) {
        await RecordRepository.getInstance().remove(rec.id);
        this.refresh();
        promptAction.showToast({ message: '已删除' });
      }
    }).catch((_e: Error) => {});
  }

  private showMenu(): void {
    promptAction.showActionMenu({
      title: this.potName,
      buttons: [
        { text: '编辑信息', color: HuJiColor.TEXT_PRIMARY },
        { text: '生成展签长图', color: HuJiColor.BRAND_ACCENT },
        { text: '包浆延时回放', color: HuJiColor.BRAND_ACCENT },
        { text: '生成数字证书', color: HuJiColor.BRAND_ACCENT },
        { text: '删除', color: HuJiColor.ERROR }
      ]
    }).then(async (result) => {
      if (result.index === 0) {
        router.pushUrl({ url: HuJiConst.ROUTE_ADD_POT, params: { potId: this.potId } });
      } else if (result.index === 1) {
        router.pushUrl({ url: HuJiConst.ROUTE_EXHIBITION_LABEL, params: { potId: this.potId } });
      } else if (result.index === 2) {
        router.pushUrl({ url: 'pages/PolishVideoPage', params: { potId: this.potId } });
      } else if (result.index === 3) {
        router.pushUrl({ url: 'pages/CertificatePage', params: { potId: this.potId } });
      } else if (result.index === 4) {
        await PotRepository.getInstance().remove(this.potId);
        await RecordRepository.getInstance().removeByPot(this.potId);
        promptAction.showToast({ message: '已删除' });
        router.back();
      }
    }).catch((_e: Error) => {});
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Row().height(44);

        if (!this.hasPot) {
          Column() {
            Text('壶不存在')
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontColor(HuJiColor.TEXT_TERTIARY);
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center);
        } else {
          Scroll() {
            Column() {
              // ===== Hero Header =====
              Stack({ alignContent: Alignment.BottomStart }) {
                // 主图:独立的缩放 + 位移动画(镜头拉近)
                PotCoverPlaceholder({
                  name: this.potName,
                  shape: this.potShape,
                  clay: this.potClay,
                  coverPath: this.potCoverPath,
                  coverHeight: 360,
                  radius: 0,
                  showLabel: true
                })
                  .opacity(this.heroOpacity)
                  .translate({ x: 0, y: this.heroOffsetY })
                  .scale({ x: this.heroScale, y: this.heroScale })
                  .blur(this.heroBlur);

                // 渐变遮罩,保证壶名区可读(ArkUI 色值用 ARGB,alpha 在前)
                Column()
                  .width('100%')
                  .height(220)
                  .linearGradient({
                    angle: 180,
                    colors: [['#00000000', 0], ['#F2000000', 1]]
                  });

                // 电影暗角 vignette:整页顶层的四周暗角,慢慢散去
                Column()
                  .width('100%')
                  .height(360)
                  .radialGradient({
                    center: ['50%', '50%'],
                    radius: '75%',
                    colors: [['#00000000', 0.55], ['#CC000000', 1]]
                  })
                  .opacity(this.vignetteOpacity)
                  .hitTestBehavior(HitTestMode.Transparent);

                // 导航栏
                Row() {
                  Text('‹')
                    .fontSize(36)
                    .fontColor(HuJiColor.TEXT_PRIMARY)
                    .padding(HuJiSize.SPACE_L)
                    .onClick(() => router.back());
                  Blank().layoutWeight(1);
                  Text('⋯')
                    .fontSize(28)
                    .fontColor(HuJiColor.TEXT_PRIMARY)
                    .padding(HuJiSize.SPACE_L)
                    .onClick(() => this.showMenu());
                }
                .width('100%')
                .position({ x: 0, y: 0 });

                // 壶名落款区
                Column() {
                  // 入库编号徽章 — 独立第 5 幕
                  if (this.potRegNumber) {
                    Text(this.potRegNumber)
                      .fontSize(10)
                      .fontColor(HuJiColor.BRAND_ACCENT)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(4)
                      .backgroundColor('#33B8743D')
                      .margin({ bottom: 8 })
                      .letterSpacing(0.5)
                      .opacity(this.regBadgeOpacity);
                  }
                  // 烫金小短线,第 3 幕从 0 宽展开到 28
                  Row()
                    .width(this.lineWidth)
                    .height(1)
                    .backgroundColor(HuJiColor.BRAND_ACCENT)
                    .opacity(0.9)
                    .margin({ bottom: 10 });
                  // 壶名 — 第 4 幕缩放 + 位移 + 淡入
                  Text(this.potName)
                    .fontSize(HuJiSize.FONT_DISPLAY)
                    .fontWeight(HuJiFont.WEIGHT_BOLD)
                    .fontColor(HuJiColor.TEXT_PRIMARY)
                    .letterSpacing(2)
                    .opacity(this.nameOpacity)
                    .translate({ x: 0, y: this.nameOffsetY })
                    .scale({ x: this.nameScale, y: this.nameScale })
                    .blur(this.nameBlur);
                  // 副标题 — 第 6 幕独立淡入
                  Text(this.potShape + ' · ' + this.potClay + (this.potAuthor ? ' · ' + this.potAuthor : ''))
                    .fontSize(HuJiSize.FONT_BODY_L)
                    .fontColor(HuJiColor.TEXT_SECONDARY)
                    .letterSpacing(1)
                    .margin({ top: HuJiSize.SPACE_S })
                    .opacity(this.subtitleOpacity);
                }
                .alignItems(HorizontalAlign.Start)
                .padding(HuJiSize.SPACE_XL);
              }
              .width('100%')
              .height(360)
              .clip(true);

              // ===== 正文区(随入场动画一起揭幕) =====
              Column() {
                // ===== Info Card =====
                Column() {
                  Row() {
                    Text('容量').fontSize(HuJiSize.FONT_BODY_M).fontColor(HuJiColor.TEXT_TERTIARY).width(60);
                    Text(this.potCapacityMl > 0 ? `${this.potCapacityMl} ml` : '—')
                      .fontSize(HuJiSize.FONT_BODY_M).fontColor(HuJiColor.TEXT_PRIMARY).layoutWeight(1);
                  }.width('100%').padding({ top: 8, bottom: 8 });

                  Row() {
                    Text('购入').fontSize(HuJiSize.FONT_BODY_M).fontColor(HuJiColor.TEXT_TERTIARY).width(60);
                    Text(this.potPurchaseDate > 0 ? HuJiUtils.formatDateDot(this.potPurchaseDate) : '—')
                      .fontSize(HuJiSize.FONT_BODY_M).fontColor(HuJiColor.TEXT_PRIMARY).layoutWeight(1);
                  }.width('100%').padding({ top: 8, bottom: 8 });

                  Row() {
                    Text('价格').fontSize(HuJiSize.FONT_BODY_M).fontColor(HuJiColor.TEXT_TERTIARY).width(60);
                    Text(this.potPurchasePrice > 0 ? `¥ ${HuJiUtils.fmtNum(this.potPurchasePrice)}` : '—')
                      .fontSize(HuJiSize.FONT_BODY_M).fontColor(HuJiColor.TEXT_PRIMARY).layoutWeight(1);
                  }.width('100%').padding({ top: 8, bottom: 8 });

                  Row() {
                    Text('来源').fontSize(HuJiSize.FONT_BODY_M).fontColor(HuJiColor.TEXT_TERTIARY).width(60);
                    Text(this.potSource || '—')
                      .fontSize(HuJiSize.FONT_BODY_M).fontColor(HuJiColor.TEXT_PRIMARY).layoutWeight(1);
                  }.width('100%').padding({ top: 8, bottom: 8 });

                  if (this.potNote) {
                    Column() {
                      Text('备注')
                        .fontSize(HuJiSize.FONT_CAPTION)
                        .fontColor(HuJiColor.TEXT_TERTIARY);
                      Text(this.potNote)
                        .fontSize(HuJiSize.FONT_BODY_M)
                        .fontColor(HuJiColor.TEXT_PRIMARY)
                        .lineHeight(22)
                        .margin({ top: 6 });
                    }
                    .alignItems(HorizontalAlign.Start)
                    .width('100%')
                    .padding({ top: HuJiSize.SPACE_M });
                  }

                  if (this.potRegCode) {
                    Row() {
                      Column() {
                        Text('壶籍印章')
                          .fontSize(9)
                          .fontColor(HuJiColor.BRAND_ACCENT)
                          .opacity(0.7);
                        Text('HJ')
                          .fontSize(14)
                          .fontWeight(HuJiFont.WEIGHT_BOLD)
                          .fontColor(HuJiColor.BRAND_ACCENT)
                          .margin({ top: 2 });
                        Text(this.potRegCode)
                          .fontSize(11)
                          .fontColor(HuJiColor.BRAND_ACCENT)
                          .letterSpacing(1)
                          .margin({ top: 2 });
                      }
                      .alignItems(HorizontalAlign.Center)
                      .justifyContent(FlexAlign.Center)
                      .width(70)
                      .height(70)
                      .border({ width: 2, color: HuJiColor.BRAND_ACCENT })
                      .borderRadius(8);

                      Column() {
                        Text('数字身份证')
                          .fontSize(HuJiSize.FONT_CAPTION)
                          .fontColor(HuJiColor.TEXT_TERTIARY);
                        Text('由壶指纹衍生,独一无二')
                          .fontSize(10)
                          .fontColor(HuJiColor.TEXT_TERTIARY)
                          .opacity(0.6)
                          .margin({ top: 4 });
                        if (this.potRegNumber) {
                          Text(`入库：${this.potRegNumber}`)
                            .fontSize(10)
                            .fontColor(HuJiColor.TEXT_SECONDARY)
                            .margin({ top: 6 });
                        }
                      }
                      .alignItems(HorizontalAlign.Start)
                      .margin({ left: HuJiSize.SPACE_L });
                    }
                    .width('100%')
                    .padding({ top: HuJiSize.SPACE_L });
                  }
                }
                .width('90%')
                .padding(HuJiSize.SPACE_L)
                .backgroundColor(HuJiColor.SURFACE)
                .borderRadius(HuJiSize.RADIUS_L)
                .margin({ top: HuJiSize.SPACE_L });

                // ===== Stats Card =====
                Row() {
                  StatBlock({ value: this.daysSinceFirst.toString(), unit: '天', label: '相伴时光', accent: true });
                  Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
                  StatBlock({ value: this.records.length.toString(), unit: '次', label: '养护记录' });
                  Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
                  StatBlock({ value: this.computePolish(), unit: '°', label: '包浆评分' });
                }
                .width('90%')
                .padding(HuJiSize.SPACE_L)
                .backgroundColor(HuJiColor.SURFACE)
                .borderRadius(HuJiSize.RADIUS_L)
                .margin({ top: HuJiSize.SPACE_L })
                .justifyContent(FlexAlign.SpaceAround);

                // ===== Timeline with 手卷/时间轴 toggle =====
                Column() {
                  Row() {
                    SectionHeader({ title: '养壶时光', subtitle: '自添加之日起的每一次养护' })
                      .layoutWeight(1);
                    Row() {
                      Text('手卷')
                        .fontSize(HuJiSize.FONT_CAPTION)
                        .fontColor(this.timelineMode === 0 ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
                        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                        .borderRadius(12)
                        .backgroundColor(this.timelineMode === 0 ? '#33B8743D' : '#00000000')
                        .onClick(() => {
                          this.timelineMode = 0;
                        });
                      Text('时间轴')
                        .fontSize(HuJiSize.FONT_CAPTION)
                        .fontColor(this.timelineMode === 1 ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
                        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                        .borderRadius(12)
                        .backgroundColor(this.timelineMode === 1 ? '#33B8743D' : '#00000000')
                        .margin({ left: 4 })
                        .onClick(() => {
                          this.timelineMode = 1;
                        });
                    };
                  }
                  .width('90%');

                  if (this.records.length === 0) {
                    EmptyState({
                      title: '还没有打卡',
                      subtitle: '为它拍下第一张照片吧',
                      actionText: '开始打卡',
                      onAction: () => {
                        router.pushUrl({ url: HuJiConst.ROUTE_CHECKIN, params: { potId: this.potId } });
                      }
                    });
                  } else if (this.timelineMode === 0) {
                    this.Handscroll();
                  } else {
                    this.VerticalTimeline();
                  }
                }
                .width('100%')
                .alignItems(HorizontalAlign.Center);

                Row().height(120);
              }
              .width('100%')
              .opacity(this.contentOpacity)
              .translate({ x: 0, y: this.contentOffsetY });
            }
            .width('100%');
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring);

          // 底部 CTA
          Row() {
            Row()
              .width(48)
              .height(48)
              .borderRadius(24)
              .backgroundColor(HuJiColor.SURFACE_ELEVATED);

            Row() {
              Text('为它拍一张今日的样子')
                .fontSize(HuJiSize.FONT_BODY_L)
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .fontColor(HuJiColor.TEXT_PRIMARY);
            }
            .layoutWeight(1)
            .height(48)
            .justifyContent(FlexAlign.Center)
            .borderRadius(24)
            .backgroundColor(HuJiColor.BRAND_PRIMARY)
            .margin({ left: 12 })
            .onClick(() => {
              router.pushUrl({ url: HuJiConst.ROUTE_CHECKIN, params: { potId: this.potId } });
            });
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 12, bottom: 32 })
          .backgroundColor(HuJiColor.BG_SECONDARY)
          .border({ width: { top: 0.5 }, color: HuJiColor.DIVIDER });
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(HuJiColor.BG_PRIMARY);

      // ===== Splash 厂标式字幕卡(电影开场) =====
      if (this.stageOpacity > 0.01) {
        Stack({ alignContent: Alignment.Center }) {
          // 舞台压暗层 — 用深褐品牌色,非纯黑
          Column()
            .width('100%')
            .height('100%')
            .linearGradient({
              angle: 160,
              colors: [['#1A120B', 0], ['#0C0805', 0.5], ['#120A06', 1]]
            });

          // 字幕卡本体
          Column() {
            // 上菱形
            Text('◆')
              .fontSize(10)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .opacity(this.splashOrnamentOpacity * 0.7)
              .margin({ bottom: 12 });
            // 上烫金线
            Row()
              .width(this.splashLineWidth)
              .height(0.8)
              .backgroundColor(HuJiColor.BRAND_ACCENT)
              .opacity(0.85);
            // 品牌小字
            Text('壶 记 · 私 人 珍 藏')
              .fontSize(9)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .letterSpacing(4)
              .opacity(this.splashOrnamentOpacity * 0.85)
              .margin({ top: 14 });
            // 壶名大字
            Text(this.potName)
              .fontSize(52)
              .fontWeight(HuJiFont.WEIGHT_BOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .letterSpacing(6)
              .textAlign(TextAlign.Center)
              .opacity(this.splashOpacity)
              .margin({ top: 14, bottom: 10 });
            // 副标题
            Text(`${this.potShape || ''} · ${this.potClay || ''}`)
              .fontSize(12)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .letterSpacing(3)
              .opacity(this.splashOpacity);
            if (this.potAuthor) {
              Text(`【${this.potAuthor} 制】`)
                .fontSize(10)
                .fontColor(HuJiColor.TEXT_SECONDARY)
                .opacity(this.splashOpacity * 0.85)
                .letterSpacing(1)
                .margin({ top: 6 });
            }
            // 下烫金线
            Row()
              .width(this.splashLineWidth)
              .height(0.8)
              .backgroundColor(HuJiColor.BRAND_ACCENT)
              .opacity(0.85)
              .margin({ top: 16 });
            // 下菱形
            Text('◆')
              .fontSize(10)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .opacity(this.splashOrnamentOpacity * 0.7)
              .margin({ top: 12 });
          }
          .alignItems(HorizontalAlign.Center)
          .scale({ x: this.splashScale, y: this.splashScale });

          // 品牌落款:屏幕底部"HUJI · PRIVATE COLLECTION"
          Column() {
            Text('HUJI · PRIVATE COLLECTION')
              .fontSize(8)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .letterSpacing(3)
              .opacity(this.splashOrnamentOpacity * 0.4);
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .position({ x: 0, y: '90%' });
        }
        .width('100%')
        .height('100%')
        .opacity(this.stageOpacity)
        .hitTestBehavior(HitTestMode.Transparent);
      }
    }
    .width('100%')
    .height('100%');
  }

  /** 手卷式水平时间线 */
  @Builder
  Handscroll() {
    Scroll() {
      Row() {
        // 手卷起首:卷轴装饰
        Column() {
          Row()
            .width(3)
            .height(280)
            .linearGradient({
              angle: 180,
              colors: [['#5C3220', 0], ['#8C5A2E', 0.5], ['#5C3220', 1]]
            });
        }
        .height(320)
        .justifyContent(FlexAlign.Center)
        .margin({ left: HuJiSize.SPACE_M, right: HuJiSize.SPACE_L });

        ForEach(this.records, (rec: PotRecord, idx: number) => {
          this.HandscrollCard(rec, idx);
        }, (item: PotRecord) => item.id + '_' + this.refreshCount.toString());

        // 手卷末尾:同装饰
        Column() {
          Row()
            .width(3)
            .height(280)
            .linearGradient({
              angle: 180,
              colors: [['#5C3220', 0], ['#8C5A2E', 0.5], ['#5C3220', 1]]
            });
        }
        .height(320)
        .justifyContent(FlexAlign.Center)
        .margin({ left: HuJiSize.SPACE_S, right: HuJiSize.SPACE_XL });
      }
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
    .edgeEffect(EdgeEffect.Spring)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  HandscrollCard(rec: PotRecord, idx: number) {
    Column() {
      // 顶部:日期 + 金线
      Column() {
        Text(HuJiUtils.formatDateDot(rec.createdAt))
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .letterSpacing(1);
        Text(HuJiUtils.formatTime(rec.createdAt))
          .fontSize(9)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 2 });
        Row()
          .width(24)
          .height(1)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.7)
          .margin({ top: 6 });
      }
      .alignItems(HorizontalAlign.Center)
      .width('100%')
      .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_S });

      // 中间:照片或占位
      if (rec.imagePath) {
        Image(rec.imagePath)
          .width('100%')
          .height(150)
          .objectFit(ImageFit.Cover)
          .borderRadius(HuJiSize.RADIUS_S);
      } else {
        Column() {
          Text('◈')
            .fontSize(28)
            .fontColor(HuJiColor.BRAND_DARK)
            .opacity(0.5);
        }
        .width('100%')
        .height(150)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(HuJiColor.SURFACE_ELEVATED)
        .borderRadius(HuJiSize.RADIUS_S);
      }

      // 底部:茶种/心情 + 短笔记
      Column() {
        if (rec.tea || rec.mood) {
          Row() {
            if (rec.tea) {
              Text(rec.tea)
                .fontSize(9)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(6)
                .backgroundColor('#33B8743D')
                .margin({ right: 4 });
            }
            if (rec.mood) {
              Text(rec.mood)
                .fontSize(9)
                .fontColor(HuJiColor.SUCCESS)
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(6)
                .backgroundColor('#1A7FA666');
            }
          }
          .margin({ top: HuJiSize.SPACE_S });
        }
        if (rec.note) {
          Text(rec.note)
            .fontSize(11)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .lineHeight(16)
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: HuJiSize.SPACE_S });
        }
        // 序号印章
        Text(`第 ${this.records.length - idx} 次`)
          .fontSize(9)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .opacity(0.6)
          .margin({ top: HuJiSize.SPACE_S });
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ left: HuJiSize.SPACE_S, right: HuJiSize.SPACE_S, bottom: HuJiSize.SPACE_M });
    }
    .width(220)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_M)
    .border({ width: 0.5, color: HuJiColor.BRAND_DARK })
    .margin({ right: HuJiSize.SPACE_M })
    .padding({ left: HuJiSize.SPACE_S, right: HuJiSize.SPACE_S })
    .gesture(
      LongPressGesture()
        .onAction(() => this.showRecordMenu(rec))
    );
  }

  /** 原纵向时间轴 */
  @Builder
  VerticalTimeline() {
    Column() {
      ForEach(this.records, (rec: PotRecord, idx: number) => {
        Row() {
          Column() {
            Circle({ width: 12, height: 12 })
              .fill(HuJiColor.BRAND_ACCENT);
            if (idx !== this.records.length - 1) {
              Column()
                .width(2)
                .layoutWeight(1)
                .backgroundColor(HuJiColor.DIVIDER);
            }
          }
          .width(20)
          .alignItems(HorizontalAlign.Center);

          Column() {
            Row() {
              Text(HuJiUtils.formatDateDot(rec.createdAt))
                .fontSize(HuJiSize.FONT_BODY_M)
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .fontColor(HuJiColor.TEXT_PRIMARY);
              Blank().layoutWeight(1);
              Text(HuJiUtils.formatTime(rec.createdAt))
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(HuJiColor.TEXT_TERTIARY);
            }
            .width('100%');

            if (rec.tea || rec.mood) {
              Row() {
                if (rec.tea) {
                  Text(rec.tea)
                    .fontSize(10)
                    .fontColor(HuJiColor.BRAND_ACCENT)
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .borderRadius(8)
                    .backgroundColor('#33B8743D')
                    .margin({ right: 6 });
                }
                if (rec.mood) {
                  Text(rec.mood)
                    .fontSize(10)
                    .fontColor(HuJiColor.SUCCESS)
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .borderRadius(8)
                    .backgroundColor('#1A7FA666');
                }
              }
              .margin({ top: 8 });
            }

            if (rec.imagePath) {
              Stack() {
                Image(rec.imagePath)
                  .width('100%')
                  .height(180)
                  .borderRadius(HuJiSize.RADIUS_S)
                  .objectFit(ImageFit.Cover);
                Column()
                  .width('100%')
                  .height(180)
                  .gesture(
                    LongPressGesture()
                      .onAction(() => this.showRecordMenu(rec))
                  );
              }
              .width('100%')
              .margin({ top: 8 });
            }

            if (rec.note) {
              Text(rec.note)
                .fontSize(HuJiSize.FONT_BODY_M)
                .fontColor(HuJiColor.TEXT_SECONDARY)
                .lineHeight(22)
                .margin({ top: 8 });
            }
          }
          .alignItems(HorizontalAlign.Start)
          .padding(HuJiSize.SPACE_M)
          .backgroundColor(HuJiColor.SURFACE)
          .borderRadius(HuJiSize.RADIUS_M)
          .layoutWeight(1)
          .margin({ left: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M })
          .gesture(
            LongPressGesture()
              .onAction(() => this.showRecordMenu(rec))
          );
        }
        .alignItems(VerticalAlign.Top)
        .width('100%');
      }, (item: PotRecord) => item.id + '_' + this.refreshCount.toString());
    }
    .width('90%');
  }
}
