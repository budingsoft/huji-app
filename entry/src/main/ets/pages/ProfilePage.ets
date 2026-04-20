import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';
import { UserService } from '../service/UserService';
import { VipGuard } from '../service/VipGuard';
import { UserProfile } from '../model/User';
import { StatBlock } from '../components/StatBlock';

interface MenuItem {
  icon: string;
  title: string;
  sub: string;
  route: string;
}

@Component
export struct ProfilePage {
  @StorageLink('globalRefreshKey') @Watch('onRefreshKeyChange') refreshKey: number = 0;
  @State user: UserProfile = UserProfile.defaults();

  aboutToAppear(): void {
    this.refresh();
  }

  onRefreshKeyChange(): void {
    this.refresh();
  }

  private refresh(): void {
    this.user = UserService.getInstance().refreshStats();
  }

  private menuItems(): MenuItem[] {
    return [
      { icon: '✦', title: '会员中心', sub: VipGuard.FREE_PROMOTION ? '限时免费体验全部功能' : this.vipStatusText(), route: HuJiConst.ROUTE_MEMBERSHIP },
      { icon: '◫', title: '高级统计', sub: '图表 / 排行 / 趋势', route: 'pages/StatsPage' },
      // { icon: '◐', title: '主题中心', sub: '4 套紫砂主题', route: 'pages/ThemePage' },
      { icon: '⚙', title: '设置', sub: '提醒 / 数据', route: HuJiConst.ROUTE_SETTINGS },
      { icon: 'i', title: '关于壶记', sub: 'v' + HuJiConst.APP_VERSION, route: HuJiConst.ROUTE_ABOUT }
    ];
  }

  private vipStatusText(): string {
    const us = UserService.getInstance();
    if (us.isLifetime()) return '终身会员';
    if (us.isInTrial()) return `试用中 · 还剩 ${us.vipDaysLeft()} 天`;
    if (us.isVip()) return `会员 · 还剩 ${us.vipDaysLeft()} 天`;
    return '解锁全部功能';
  }

  private vipBadgeLabel(): string {
    const us = UserService.getInstance();
    if (us.isLifetime()) return '终身';
    if (us.isInTrial()) return '试用';
    return 'VIP';
  }

  private userSubtitle(): string {
    const us = UserService.getInstance();
    if (us.isLifetime()) return '终身会员 · 感谢支持壶记';
    if (us.isInTrial()) return `试用中,还剩 ${us.vipDaysLeft()} 天`;
    if (us.isVip()) return `会员有效期还剩 ${us.vipDaysLeft()} 天`;
    return '加入会员,解锁完整养壶记录';
  }

  build() {
    Column() {
      Row().height(44);

      Scroll() {
        Column() {
          // 用户卡片
          this.UserHeader();

          // 免费推广期隐藏付费提示；收费时改 VipGuard.FREE_PROMOTION = false 即恢复
          if (!VipGuard.FREE_PROMOTION && UserService.getInstance().isAboutToExpire()) {
            this.ExpireBanner();
          }

          if (!VipGuard.FREE_PROMOTION && !UserService.getInstance().isVip()) {
            this.UpgradeBanner();
          }

          // 统计
          this.StatsCard();

          // 菜单
          Column() {
            ForEach(this.menuItems(), (item: MenuItem) => {
              this.MenuRow(item);
            }, (item: MenuItem) => item.title);
          }
          .width('92%')
          .margin({ top: HuJiSize.SPACE_L });

          // 品牌脚标
          Column() {
            Text('壶记')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .opacity(0.6);
            Text('让每一把壶,都有自己的成长日记')
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .opacity(0.6)
              .margin({ top: 4 });
          }
          .alignItems(HorizontalAlign.Center)
          .width('100%')
          .margin({ top: HuJiSize.SPACE_HUGE });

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
  UserHeader() {
    Row() {
      // 头像
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(72)
          .height(72)
          .borderRadius(36)
          .linearGradient({
            angle: 135,
            colors: [['#B8743D', 0], ['#5C3220', 1]]
          });
        Text(this.user.nickname.charAt(0))
          .fontSize(28)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
      }

      Column() {
        Row() {
          Text(this.user.nickname)
            .fontSize(HuJiSize.FONT_TITLE_M)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY);
          if (UserService.getInstance().isVip()) {
            Text(this.vipBadgeLabel())
              .fontSize(10)
              .fontColor(HuJiColor.TEXT_INVERSE)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(6)
              .backgroundColor(HuJiColor.BRAND_ACCENT)
              .margin({ left: 8 });
          }
        }
        Text(this.userSubtitle())
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 6 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: HuJiSize.SPACE_L });
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .margin({ top: HuJiSize.SPACE_L });
  }

  @Builder
  ExpireBanner() {
    Row() {
      Text('⚠')
        .fontSize(16)
        .fontColor(HuJiColor.WARNING)
        .margin({ right: 8 });
      Text(`会员还剩 ${UserService.getInstance().vipDaysLeft()} 天 · 续费享受不间断`)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1);
      Text('续费 ›')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.BRAND_ACCENT);
    }
    .width('92%')
    .padding(HuJiSize.SPACE_M)
    .backgroundColor('#33D4A24A')
    .borderRadius(HuJiSize.RADIUS_S)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_M })
    .onClick(() => {
      router.pushUrl({ url: HuJiConst.ROUTE_MEMBERSHIP });
    });
  }

  @Builder
  UpgradeBanner() {
    Row() {
      Column() {
        Text('壶记会员')
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor('#1A0E08');
        Text(this.user.trialUsed ? '解锁无限壶藏 · ¥38/年起' : '7 天免费试用,无需支付')
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor('#3A1F12')
          .opacity(0.85)
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);
      Text(this.user.trialUsed ? '开通 ›' : '试用 ›')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor('#1A0E08')
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .borderRadius(16)
        .backgroundColor('#FFFFFFCC');
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .linearGradient({
      angle: 135,
      colors: [['#D4AF7A', 0], ['#B8743D', 1]]
    })
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_M })
    .onClick(() => {
      router.pushUrl({ url: HuJiConst.ROUTE_MEMBERSHIP });
    });
  }

  @Builder
  StatsCard() {
    Row() {
      StatBlock({ value: this.user.totalPots.toString(), unit: '把', label: '我的壶藏', accent: true });
      Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
      StatBlock({ value: this.user.totalRecords.toString(), unit: '次', label: '累计养护' });
      Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
      StatBlock({ value: this.user.streakDays.toString(), unit: '天', label: '连续打卡' });
      Divider().vertical(true).height(40).color(HuJiColor.DIVIDER).margin({ left: 12, right: 12 });
      StatBlock({ value: this.user.longestStreak.toString(), unit: '天', label: '最长记录' });
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center)
    .justifyContent(FlexAlign.SpaceAround);
  }

  @Builder
  MenuRow(item: MenuItem) {
    Row() {
      Text(item.icon)
        .fontSize(20)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .width(40)
        .textAlign(TextAlign.Center);

      Column() {
        Text(item.title)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(item.sub)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 2 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      Text('›')
        .fontSize(20)
        .fontColor(HuJiColor.TEXT_TERTIARY);
    }
    .width('100%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ bottom: HuJiSize.SPACE_S })
    .onClick(() => {
      router.pushUrl({ url: item.route });
    });
  }
}
