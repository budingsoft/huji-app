import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';
import { Pot } from '../model/Pot';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { UserService } from '../service/UserService';
import { AmbientAudioService } from '../service/AmbientAudioService';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';

/**
 * 数字展馆 — 私人珍藏沉浸式浏览
 *
 * 垂直翻页 Swiper,每屏一把壶:顶光 + Ken Burns 主图 + 镜像倒影
 * + 木纹底座 + 篆刻展牌。支持 idle 30s 自动导览、环境音、长按展牌、展馆取名。
 */
@Entry
@Component
struct GalleryPage {
  @State pots: Pot[] = [];
  @State galleryName: string = '';
  @State currentIndex: number = 0;
  @State autoTour: boolean = false;

  // Ken Burns 全局状态(所有 scene 共享,因只有一屏可见)
  @State kenBurnsScale: number = 1.0;
  @State kenBurnsTranslateX: number = 0;

  // 环境音
  @State audioOn: boolean = false;
  @State audioAvailable: boolean = true;

  // 长按展牌 modal
  @State showNamePlate: boolean = false;
  @State selectedPot: Pot | null = null;

  // 展馆取名 modal
  @State showNameEditor: boolean = false;
  @State editNameInput: string = '';

  private idleTimer: number = -1;
  private swiperController: SwiperController = new SwiperController();

  aboutToAppear(): void {
    this.loadPots();
    this.galleryName = UserService.getInstance().get().galleryName || '';
    // 延迟触发 Ken Burns 循环动画(由 .animation() 属性驱动)
    setTimeout(() => {
      this.kenBurnsScale = 1.08;
      this.kenBurnsTranslateX = 6;
    }, 200);
    this.startIdleTimer();
  }

  onPageShow(): void {
    this.loadPots();
    this.galleryName = UserService.getInstance().get().galleryName || '';
  }

  aboutToDisappear(): void {
    if (this.idleTimer >= 0) {
      clearTimeout(this.idleTimer);
      this.idleTimer = -1;
    }
    AmbientAudioService.getInstance().release();
  }

  private loadPots(): void {
    const list = PotRepository.getInstance().list();
    const rr = RecordRepository.getInstance();
    this.pots = list.slice().sort((a: Pot, b: Pot) => {
      if (a.pinned !== b.pinned) return a.pinned ? -1 : 1;
      const ta = rr.latestTsOfPot(a.id) || a.createdAt;
      const tb = rr.latestTsOfPot(b.id) || b.createdAt;
      return tb - ta;
    });
  }

  private startIdleTimer(): void {
    if (this.idleTimer >= 0) clearTimeout(this.idleTimer);
    this.idleTimer = setTimeout(() => {
      this.autoTour = true;
    }, 30 * 1000);
  }

  private resetIdleTimer(): void {
    if (this.autoTour) this.autoTour = false;
    this.startIdleTimer();
  }

  private async toggleAudio(): Promise<void> {
    const svc = AmbientAudioService.getInstance();
    if (svc.isPlaying()) {
      await svc.stop();
      this.audioOn = false;
    } else {
      const ctx = getContext(this) as common.UIAbilityContext;
      const ok = await svc.start(ctx);
      this.audioOn = ok;
      this.audioAvailable = svc.isAvailable();
      if (!ok && !svc.isAvailable()) {
        promptAction.showToast({ message: '未找到环境音文件' });
      }
    }
    this.resetIdleTimer();
  }

  private openNameEditor(): void {
    this.editNameInput = this.galleryName;
    this.showNameEditor = true;
    this.resetIdleTimer();
  }

  private async saveGalleryName(): Promise<void> {
    const name = this.editNameInput.trim().substring(0, 12);
    const svc = UserService.getInstance();
    const u = svc.get();
    u.galleryName = name;
    await svc.update(u);
    this.galleryName = name;
    this.showNameEditor = false;
  }

  private formattedHeaderTitle(): string {
    if (this.galleryName) return `${this.galleryName} · 藏`;
    return '私 人 珍 藏';
  }

  private computeDaysOwned(p: Pot): number {
    return HuJiUtils.daysBetween(p.createdAt, Date.now()) + 1;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // ===== 底层深色画廊墙 =====
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 180,
          colors: [['#0C0805', 0], ['#1A120B', 0.5], ['#0C0805', 1]]
        });

      if (this.pots.length === 0) {
        this.EmptyGallery();
      } else {
        Swiper(this.swiperController) {
          ForEach(this.pots, (pot: Pot, idx: number) => {
            this.GalleryScene(pot, idx);
          }, (pot: Pot) => pot.id);
        }
        .vertical(true)
        .loop(true)
        .indicator(false)
        .autoPlay(this.autoTour)
        .interval(5000)
        .duration(1200)
        .curve(Curve.FastOutSlowIn)
        .width('100%')
        .height('100%')
        .onChange((idx: number) => {
          this.currentIndex = idx;
          this.resetIdleTimer();
        });
      }

      // ===== 顶层叠层 =====
      this.TopOverlay();
      this.BottomHint();

      // ===== 自动导览提示 =====
      if (this.autoTour) {
        Row() {
          Text('● 自动导览中')
            .fontSize(10)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .letterSpacing(1)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(10)
            .backgroundColor('#CC000000')
            .border({ width: 0.5, color: HuJiColor.BRAND_ACCENT });
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .position({ x: 0, y: 100 });
      }

      // ===== 长按展牌 modal =====
      if (this.showNamePlate && this.selectedPot) {
        this.NamePlateModal();
      }

      // ===== 展馆取名 modal =====
      if (this.showNameEditor) {
        this.EditNameModal();
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#0C0805');
  }

  @Builder
  TopOverlay() {
    Column() {
      Row().height(44);
      Row() {
        // 返回
        Text('‹')
          .fontSize(32)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .padding(HuJiSize.SPACE_M)
          .onClick(() => router.back());

        Blank().layoutWeight(1);

        // 展馆名 + 印章(可点击编辑)
        Row() {
          Text(this.formattedHeaderTitle())
            .fontSize(13)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .letterSpacing(3)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD);
          // 篆刻小印章
          Text('藏')
            .fontSize(10)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor('#F5E9D3')
            .backgroundColor('#8B1A1A')
            .width(18)
            .height(18)
            .textAlign(TextAlign.Center)
            .borderRadius(2)
            .border({ width: 1, color: '#5C1010' })
            .margin({ left: 8 });
        }
        .padding({ left: HuJiSize.SPACE_M, right: HuJiSize.SPACE_M, top: 6, bottom: 6 })
        .onClick(() => this.openNameEditor());

        Blank().layoutWeight(1);

        // 环境音开关
        Text(this.audioOn ? '♪' : '♫')
          .fontSize(20)
          .fontColor(this.audioOn ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
          .opacity(this.audioAvailable ? 1 : 0.3)
          .padding(HuJiSize.SPACE_M)
          .onClick(() => this.toggleAudio());
      }
      .width('100%');
    }
    .width('100%')
    .hitTestBehavior(HitTestMode.Transparent);
  }

  @Builder
  BottomHint() {
    Column() {
      // 页码指示
      if (this.pots.length > 0) {
        Text(`${this.currentIndex + 1} · ${this.pots.length}`)
          .fontSize(11)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .letterSpacing(2)
          .opacity(0.7);
        Text('↑ 上滑浏览下一件藏品')
          .fontSize(9)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .letterSpacing(1)
          .opacity(0.5)
          .margin({ top: 4 });
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .position({ x: 0, y: '92%' });
  }

  @Builder
  GalleryScene(pot: Pot, idx: number) {
    Stack({ alignContent: Alignment.Center }) {
      // === 顶光锥(自顶部向下的聚光灯)===
      // ArkUI 用 ARGB 顺序,alpha 必须放前面:#AARRGGBB
      // 0A=4% 0C=5% 12=7% 1A=10% 20=12%
      Column()
        .width('100%')
        .height('100%')
        .radialGradient({
          center: ['50%', '-5%'],
          radius: '50%',
          colors: [
            ['#12D4AF7A', 0],      // 中心 7% 烫金
            ['#08D4AF7A', 0.35],   // 过渡 3%
            ['#00000000', 0.75]    // 边缘完全透明
          ]
        });

      // === 主展品布局 ===
      Column() {
        // 入库编号浮标
        if (pot.registrationNumber) {
          Text(pot.registrationNumber)
            .fontSize(9)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .letterSpacing(1)
            .opacity(0.75)
            .padding({ left: 10, right: 10, top: 3, bottom: 3 })
            .border({ width: 0.5, color: HuJiColor.BRAND_ACCENT })
            .borderRadius(10);
        }

        Row().height(HuJiSize.SPACE_L);

        // === Ken Burns 主图 ===
        Column() {
          PotCoverPlaceholder({
            name: pot.name,
            shape: pot.shape,
            clay: pot.clay,
            coverPath: pot.coverPath,
            coverHeight: 260,
            contain: true,
            radius: HuJiSize.RADIUS_M,
            showLabel: true
          });
        }
        .width('72%')
        .translate({ x: this.kenBurnsTranslateX, y: 0 })
        .scale({ x: this.kenBurnsScale, y: this.kenBurnsScale })
        .animation({
          duration: 12000,
          curve: Curve.EaseInOut,
          iterations: -1,
          playMode: PlayMode.Alternate
        });

        // === 底托光环(壶身下方的弱光晕,暗示置于发光基座上)===
        Row()
          .width('58%')
          .height(14)
          .margin({ top: 4 })
          .linearGradient({
            angle: 180,
            colors: [['#1AD4AF7A', 0], ['#00000000', 1]]  // 烫金从 10% 渐隐
          });

        // === 木纹陈列底座 ===
        this.ShelfBase();

        Row().height(HuJiSize.SPACE_L);

        // === 篆刻展牌 ===
        Column() {
          Text(pot.name)
            .fontSize(32)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .letterSpacing(4)
            .textAlign(TextAlign.Center);
          Row()
            .width(24)
            .height(0.5)
            .backgroundColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.6)
            .margin({ top: 10, bottom: 10 });
          Text((pot.shape || '—') + ' · ' + (pot.clay || '—'))
            .fontSize(12)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .letterSpacing(2);
          if (pot.author) {
            Text('【 ' + pot.author + ' 制 】')
              .fontSize(10)
              .fontColor(HuJiColor.TEXT_SECONDARY)
              .opacity(0.8)
              .letterSpacing(1)
              .margin({ top: 6 });
          }
        }
        .alignItems(HorizontalAlign.Center)
        .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_L });
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .justifyContent(FlexAlign.Center)
      .padding({ top: 80, bottom: 60 });
    }
    .width('100%')
    .height('100%')
    .priorityGesture(
      GestureGroup(GestureMode.Exclusive,
        // 长按优先识别(声明在前即优先)
        LongPressGesture({ repeat: false, duration: 450 })
          .onAction(() => {
            this.selectedPot = pot;
            this.showNamePlate = true;
            this.resetIdleTimer();
          }),
        // 短按 → 跳详情
        TapGesture({ count: 1, fingers: 1 })
          .onAction(() => {
            this.resetIdleTimer();
            router.pushUrl({ url: HuJiConst.ROUTE_DETAIL, params: { potId: pot.id } });
          })
      )
    );
  }

  @Builder
  ShelfBase() {
    Column() {
      // 顶部烫金细线(隔板上边缘反光)
      Row()
        .width('78%')
        .height(0.5)
        .backgroundColor(HuJiColor.BRAND_ACCENT)
        .opacity(0.5);
      // 木纹横条
      Row()
        .width('78%')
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
        })
        .margin({ top: 1 });
      // 投影
      Row()
        .width('78%')
        .height(6)
        .linearGradient({
          angle: 180,
          colors: [['#99000000', 0], ['#00000000', 1]]
        });
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center);
  }

  @Builder
  EmptyGallery() {
    Column() {
      Text('◈')
        .fontSize(64)
        .fontColor(HuJiColor.BRAND_DARK)
        .opacity(0.5);
      Text('展馆空无一物')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .letterSpacing(3)
        .margin({ top: HuJiSize.SPACE_L });
      Text('回到壶柜添加第一把藏品')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .opacity(0.6)
        .letterSpacing(1)
        .margin({ top: 8 });
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center);
  }

  @Builder
  NamePlateModal() {
    Stack({ alignContent: Alignment.Center }) {
      // 遮罩(点击关闭)
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#E6000000')
        .onClick(() => {
          this.showNamePlate = false;
        });

      // 展牌卡
      Column() {
        // 顶部装饰
        Row()
          .width(40)
          .height(0.5)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.6);
        Text('◆')
          .fontSize(10)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.7)
          .margin({ top: 6, bottom: 6 });
        Text('展 牌')
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .letterSpacing(3)
          .opacity(0.7);

        // 壶名
        Text(this.selectedPot!.name)
          .fontSize(30)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .letterSpacing(3)
          .margin({ top: HuJiSize.SPACE_M, bottom: 6 });
        Text((this.selectedPot!.shape || '—') + ' · ' + (this.selectedPot!.clay || '—'))
          .fontSize(12)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .letterSpacing(1);

        Row()
          .width('50%')
          .height(0.5)
          .backgroundColor(HuJiColor.DIVIDER)
          .margin({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });

        // 信息栏
        Column() {
          this.PlateLine('作      者', this.selectedPot!.author || '—');
          this.PlateLine('容      量',
            this.selectedPot!.capacityMl > 0 ? `${this.selectedPot!.capacityMl} ml` : '—');
          this.PlateLine('入藏日期', HuJiUtils.formatDateDot(this.selectedPot!.createdAt));
          this.PlateLine('相伴时光', `${this.computeDaysOwned(this.selectedPot!)} 日`);
          this.PlateLine('累计养护',
            `${RecordRepository.getInstance().countByPot(this.selectedPot!.id)} 次`);
          if (this.selectedPot!.registrationNumber) {
            this.PlateLine('入库编号', this.selectedPot!.registrationNumber);
          }
          if (this.selectedPot!.registryCode) {
            this.PlateLine('壶籍印章', `HJ·${this.selectedPot!.registryCode}`);
          }
        }
        .width('82%')
        .padding({ top: 4, bottom: 4 });

        if (this.selectedPot!.note) {
          Row()
            .width('50%')
            .height(0.5)
            .backgroundColor(HuJiColor.DIVIDER)
            .margin({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });
          Text('"' + this.selectedPot!.note + '"')
            .fontSize(11)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .lineHeight(18)
            .letterSpacing(1)
            .textAlign(TextAlign.Center)
            .padding({ left: 20, right: 20 });
        }

        Row()
          .width(40)
          .height(0.5)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.6)
          .margin({ top: HuJiSize.SPACE_L, bottom: 8 });
        Text('◆')
          .fontSize(10)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.7);
      }
      .width('82%')
      .padding({
        top: HuJiSize.SPACE_L,
        bottom: HuJiSize.SPACE_L,
        left: HuJiSize.SPACE_M,
        right: HuJiSize.SPACE_M
      })
      .backgroundColor(HuJiColor.BG_SECONDARY)
      .borderRadius(HuJiSize.RADIUS_L)
      .border({ width: 1, color: HuJiColor.BRAND_DARK });
    }
    .width('100%')
    .height('100%');
  }

  @Builder
  PlateLine(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .letterSpacing(1)
        .width(70);
      Text(':')
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_TERTIARY);
      Text(value)
        .fontSize(12)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1)
        .margin({ left: HuJiSize.SPACE_S });
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 });
  }

  @Builder
  EditNameModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#CC000000')
        .onClick(() => {
          this.showNameEditor = false;
        });

      Column() {
        Text('为你的私人珍藏取名')
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .letterSpacing(1);
        Text('例:含翠山房 / 听松斋 / 半闲堂')
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .opacity(0.6)
          .letterSpacing(1)
          .margin({ top: 6, bottom: HuJiSize.SPACE_L });

        TextInput({ text: this.editNameInput, placeholder: '最多 12 个字' })
          .placeholderColor(HuJiColor.TEXT_TERTIARY)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .fontSize(HuJiSize.FONT_BODY_L)
          .backgroundColor(HuJiColor.SURFACE_ELEVATED)
          .height(44)
          .borderRadius(HuJiSize.RADIUS_S)
          .padding({ left: 12, right: 12 })
          .maxLength(12)
          .onChange((v: string) => {
            this.editNameInput = v;
          });

        Row() {
          Text('取消')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .layoutWeight(1)
            .height(42)
            .textAlign(TextAlign.Center)
            .borderRadius(HuJiSize.RADIUS_S)
            .backgroundColor(HuJiColor.SURFACE_ELEVATED)
            .onClick(() => {
              this.showNameEditor = false;
            });
          Blank().width(12);
          Text('落款')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
            .layoutWeight(1)
            .height(42)
            .textAlign(TextAlign.Center)
            .borderRadius(HuJiSize.RADIUS_S)
            .backgroundColor(HuJiColor.BRAND_PRIMARY)
            .onClick(() => this.saveGalleryName());
        }
        .width('100%')
        .margin({ top: HuJiSize.SPACE_L });
      }
      .width('80%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L)
      .border({ width: 0.5, color: HuJiColor.BRAND_DARK })
      .alignItems(HorizontalAlign.Center);
    }
    .width('100%')
    .height('100%');
  }
}
