import { router, promptAction } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { HuJiButton, HuJiButtonType } from '../components/HuJiButton';
import { UserService } from '../service/UserService';
import { PaymentService } from '../service/PaymentService';
import { UserProfile } from '../model/User';

interface PlanItem {
  key: string;
  name: string;
  price: string;
  origin: string;
  per: string;
  durationDays: number;
  badge: string;
}

interface BenefitItem {
  icon: string;
  title: string;
  desc: string;
}

@Entry
@Component
struct MembershipPage {
  @State user: UserProfile = UserProfile.defaults();
  @State selected: number = 1;

  private plans: PlanItem[] = [
    { key: 'month', name: '月卡', price: '¥12', origin: '', per: '/月', durationDays: 30, badge: '' },
    { key: 'year', name: '年卡', price: '¥60', origin: '¥144', per: '≈ ¥5/月', durationDays: 365, badge: '推荐 · 省 58%' },
  ];

  private benefits(): BenefitItem[] {
    return [
      { icon: '∞', title: '无限壶藏', desc: '不再受 3 把限制' },
      { icon: '◉', title: '无限照片', desc: '记录每一天' },
      { icon: '▶', title: '包浆延时', desc: '一键生成短视频' },
      { icon: '⌬', title: '数字证书', desc: '藏品可分享证书' },
      { icon: '✦', title: '专属主题', desc: '高级紫砂主题' },
      { icon: '☁', title: '云端备份', desc: '永不丢失' },
      { icon: '⚙', title: '高级统计', desc: '深度数据分析' },
      { icon: '♚', title: '会员标识', desc: '展示品味' }
    ];
  }

  aboutToAppear(): void {
    this.refresh();
    this.loadIAPPrices();
  }

  onPageShow(): void {
    this.refresh();
  }

  private refresh(): void {
    this.user = UserService.getInstance().get();
  }

  /** 从 IAP 查询真实价格，覆盖硬编码值 */
  private async loadIAPPrices(): Promise<void> {
    const svc = PaymentService.getInstance();
    if (!svc.isIAPAvailable()) return;
    const products = await svc.queryProducts();
    for (const p of products) {
      const plan = this.plans.find(item => item.key === p.planKey);
      if (plan) {
        plan.price = p.price;
      }
    }
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '会员中心' });

      Scroll() {
        Column() {
          this.HeroCard();

          if (!this.user.trialUsed && !UserService.getInstance().isVip()) {
            this.TrialBanner();
          }

          if (UserService.getInstance().isAboutToExpire()) {
            this.ExpireWarning();
          }

          this.BenefitsGrid();
          this.PlansSection();

          // 购买按钮 + 协议
          Column() {
            HuJiButton({
              label: this.purchaseLabel(),
              type: HuJiButtonType.PRIMARY,
              onTap: () => this.purchase()
            });
            Text('开通即视为同意《会员服务协议》《隐私政策》')
              .fontSize(10)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .margin({ top: 10 });
            Text('已开通?  恢复购买')
              .fontSize(11)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .margin({ top: 8 })
              .onClick(async () => {
                const result = await PaymentService.getInstance().restorePurchases();
                promptAction.showToast({ message: result.message });
                if (result.success) this.refresh();
              });
          }
          .width('92%')
          .alignSelf(ItemAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .margin({ top: HuJiSize.SPACE_L });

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

  // ========= Hero =========

  @Builder
  HeroCard() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height(180)
        .borderRadius(HuJiSize.RADIUS_XL)
        .linearGradient({
          angle: 135,
          colors: this.heroColors()
        });

      Circle({ width: 240, height: 240 })
        .fill('#00000000')
        .stroke('#FFFFFF')
        .strokeWidth(0.6)
        .opacity(0.15)
        .position({ x: '60%', y: '10%' });

      Column() {
        Row() {
          Text(this.heroIcon())
            .fontSize(28)
            .fontColor(this.heroFg());
          Text(this.heroBadge())
            .fontSize(10)
            .fontColor(this.heroFg())
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(8)
            .backgroundColor('#33000000')
            .margin({ left: 10 });
        }
        .width('100%');

        Text(this.heroTitle())
          .fontSize(HuJiSize.FONT_TITLE_M)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(this.heroFg())
          .margin({ top: 12 });

        Text(this.heroSubtitle())
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(this.heroFg())
          .opacity(0.85)
          .margin({ top: 6 });
      }
      .alignItems(HorizontalAlign.Start)
      .padding(HuJiSize.SPACE_XL)
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center);
    }
    .width('92%')
    .height(180)
    .margin({ top: HuJiSize.SPACE_L });
  }

  private heroColors(): Array<[ResourceColor, number]> {
    if (UserService.getInstance().isVip()) {
      return [['#D4AF7A', 0], ['#B8743D', 0.5], ['#5C3220', 1]];
    }
    return [['#3A2A1F', 0], ['#1A100A', 1]];
  }

  private heroFg(): string {
    return UserService.getInstance().isVip() ? '#1A0E08' : HuJiColor.TEXT_PRIMARY;
  }

  private heroIcon(): string {
    if (UserService.getInstance().isLifetime()) return '★';
    if (UserService.getInstance().isInTrial()) return '◐';
    if (UserService.getInstance().isVip()) return '✦';
    return '○';
  }

  private heroBadge(): string {
    if (UserService.getInstance().isLifetime()) return '终身会员';
    if (UserService.getInstance().isInTrial()) return '试用中';
    if (UserService.getInstance().isVip()) return '会员';
    return '免费版';
  }

  private heroTitle(): string {
    if (UserService.getInstance().isLifetime()) return '壶记 · 终身会员';
    if (UserService.getInstance().isInTrial()) return '7 天免费试用中';
    if (UserService.getInstance().isVip()) return '壶记 · 会员';
    return '壶记会员';
  }

  private heroSubtitle(): string {
    const days = UserService.getInstance().vipDaysLeft();
    if (days === -1) return '感谢支持壶记 · 永久有效';
    if (days > 0) return `剩余 ${days} 天 · 解锁全部功能`;
    return '让收藏更完整,让记忆更长久';
  }

  // ========= 横幅 =========

  @Builder
  TrialBanner() {
    Row() {
      Column() {
        Text('🎁 7 天免费试用')
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text('解锁全部功能,无需支付')
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      Text('立即试用')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .borderRadius(16)
        .backgroundColor(HuJiColor.BRAND_PRIMARY)
        .onClick(() => this.startTrial());
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor('#33B8743D')
    .borderRadius(HuJiSize.RADIUS_M)
    .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  ExpireWarning() {
    Row() {
      Text('⚠')
        .fontSize(16)
        .fontColor(HuJiColor.WARNING)
        .margin({ right: 8 });
      Text(`您的会员还剩 ${UserService.getInstance().vipDaysLeft()} 天,续费享受不间断服务`)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1);
    }
    .width('92%')
    .padding(HuJiSize.SPACE_M)
    .backgroundColor('#33D4A24A')
    .borderRadius(HuJiSize.RADIUS_S)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_M });
  }

  // ========= 权益 =========

  @Builder
  BenefitsGrid() {
    Column() {
      Text('会员权益')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });

      Grid() {
        ForEach(this.benefits(), (b: BenefitItem) => {
          GridItem() {
            this.BenefitCell(b);
          }
        }, (item: BenefitItem) => 'b-' + item.title);
      }
      .columnsTemplate('1fr 1fr')
      .columnsGap(HuJiSize.SPACE_M)
      .rowsGap(HuJiSize.SPACE_M);
    }
    .width('92%')
    .alignItems(HorizontalAlign.Start)
    .alignSelf(ItemAlign.Center);
  }

  @Builder
  BenefitCell(b: BenefitItem) {
    Row() {
      Text(b.icon)
        .fontSize(22)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .width(40)
        .textAlign(TextAlign.Center);
      Column() {
        Text(b.title)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(b.desc)
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 2 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);
    }
    .width('100%')
    .padding(HuJiSize.SPACE_M)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_M);
  }

  // ========= 套餐 =========

  @Builder
  PlansSection() {
    Column() {
      Text('选择套餐')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });

      Row() {
        ForEach(this.plans, (plan: PlanItem, idx: number) => {
          this.PlanCell(plan, idx);
        }, (item: PlanItem) => 'p-' + item.key);
      }
      .width('100%');
    }
    .width('92%')
    .alignItems(HorizontalAlign.Start)
    .alignSelf(ItemAlign.Center);
  }

  @Builder
  PlanCell(plan: PlanItem, idx: number) {
    Column() {
      if (plan.badge) {
        Text(plan.badge)
          .fontSize(9)
          .fontColor(HuJiColor.TEXT_INVERSE)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(6)
          .backgroundColor(HuJiColor.BRAND_ACCENT);
      } else {
        Row().height(16);
      }
      Text(plan.name)
        .fontSize(HuJiSize.FONT_BODY_L)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: 8 });
      Text(plan.price)
        .fontSize(HuJiSize.FONT_TITLE_L)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .margin({ top: 6 });
      if (plan.origin) {
        Text(plan.origin)
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .decoration({ type: TextDecorationType.LineThrough })
          .margin({ top: 2 });
      }
      Text(plan.per)
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ top: 4 });
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .padding(HuJiSize.SPACE_M)
    .height(160)
    .backgroundColor(this.selected === idx ? '#33B8743D' : HuJiColor.SURFACE)
    .border({
      width: this.selected === idx ? 2 : 1,
      color: this.selected === idx ? HuJiColor.BRAND_ACCENT : HuJiColor.DIVIDER
    })
    .borderRadius(HuJiSize.RADIUS_M)
    .margin({ left: 4, right: 4 })
    .onClick(() => {
      this.selected = idx;
    });
  }

  // ========= 业务 =========

  private purchaseLabel(): string {
    const plan = this.plans[this.selected];
    if (UserService.getInstance().isVip()) {
      return `续费 ${plan.name}  ${plan.price}`;
    }
    return `开通 ${plan.name}  ${plan.price}`;
  }

  private async startTrial(): Promise<void> {
    promptAction.showDialog({
      title: '开始 7 天免费试用',
      message: '试用期间可使用全部会员功能,试用期满自动恢复免费版,无需支付。',
      buttons: [
        { text: '取消', color: HuJiColor.TEXT_SECONDARY },
        { text: '开始试用', color: HuJiColor.BRAND_ACCENT }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        const ok = await UserService.getInstance().startTrial();
        if (ok) {
          promptAction.showToast({ message: '试用已开启,共 7 天' });
          this.refresh();
        } else {
          promptAction.showToast({ message: '试用已使用过' });
        }
      }
    }).catch((_e: Error) => {});
  }

  private async purchase(): Promise<void> {
    const plan = this.plans[this.selected];
    const result = await PaymentService.getInstance().purchase(plan.key);
    if (result.success) {
      promptAction.showToast({ message: result.message });
      this.refresh();
    } else {
      if (result.message !== '已取消购买') {
        promptAction.showToast({ message: result.message });
      }
    }
  }

}
