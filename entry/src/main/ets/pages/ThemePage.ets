import { router, promptAction } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { ThemeManager, ThemeProfile } from '../common/ThemeManager';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { UserService } from '../service/UserService';
import { VipGuard } from '../service/VipGuard';

@Entry
@Component
struct ThemePage {
  @State currentKey: string = ThemeManager.currentKey();
  @State themes: ThemeProfile[] = ThemeManager.themes();

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '主题中心' });

      Scroll() {
        Column() {
          Text('选择你的紫砂主题')
            .fontSize(HuJiSize.FONT_TITLE_S)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .padding({ top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_S })
            .width('92%');

          Text('每一种泥料,都是一种心境')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .padding({ bottom: HuJiSize.SPACE_M })
            .width('92%');

          ForEach(this.themes, (t: ThemeProfile) => {
            this.ThemeCard(t);
          }, (item: ThemeProfile) => 't-' + item.key);

          if (!VipGuard.FREE_PROMOTION && !UserService.getInstance().isVip()) {
            Row() {
              Text('✦  开通会员解锁全部高级主题')
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(HuJiColor.BRAND_ACCENT);
            }
            .width('92%')
            .padding(HuJiSize.SPACE_L)
            .backgroundColor('#33B8743D')
            .borderRadius(HuJiSize.RADIUS_M)
            .alignSelf(ItemAlign.Center)
            .justifyContent(FlexAlign.Center)
            .margin({ top: HuJiSize.SPACE_M })
            .onClick(() => {
              router.pushUrl({ url: 'pages/MembershipPage' });
            });
          }

          Text('提示:切换主题需要重启 App 才能完全生效')
            .fontSize(10)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .opacity(0.6)
            .margin({ top: HuJiSize.SPACE_L });

          Row().height(80);
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center);
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off);
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }

  @Builder
  ThemeCard(t: ThemeProfile) {
    Stack({ alignContent: Alignment.TopEnd }) {
      Row() {
        // 色板预览
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width(80)
            .height(80)
            .borderRadius(HuJiSize.RADIUS_M)
            .linearGradient({
              angle: 135,
              colors: [[t.brandPrimary, 0], [t.brandDark, 1]]
            });
          Circle({ width: 30, height: 30 })
            .fill('#00000000')
            .stroke(t.brandAccent)
            .strokeWidth(1.5);
        }

        Column() {
          Row() {
            Text(t.name)
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY);
            if (t.vipOnly) {
              Text('VIP')
                .fontSize(9)
                .fontColor(HuJiColor.TEXT_INVERSE)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .borderRadius(4)
                .backgroundColor(HuJiColor.BRAND_ACCENT)
                .margin({ left: 6 });
            }
          }
          // 色板小点
          Row({ space: 6 }) {
            Column().width(14).height(14).borderRadius(7).backgroundColor(t.brandPrimary);
            Column().width(14).height(14).borderRadius(7).backgroundColor(t.brandSecondary);
            Column().width(14).height(14).borderRadius(7).backgroundColor(t.brandAccent);
            Column().width(14).height(14).borderRadius(7).backgroundColor(t.bgPrimary).border({ width: 0.5, color: HuJiColor.DIVIDER });
          }
          .margin({ top: 8 });
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: HuJiSize.SPACE_L });

        if (this.currentKey === t.key) {
          Text('✓')
            .fontSize(20)
            .fontColor(HuJiColor.BRAND_ACCENT);
        }
      }
      .width('92%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L)
      .border({
        width: this.currentKey === t.key ? 2 : 1,
        color: this.currentKey === t.key ? HuJiColor.BRAND_ACCENT : HuJiColor.DIVIDER
      })
      .alignSelf(ItemAlign.Center)
      .margin({ bottom: HuJiSize.SPACE_M })
      .onClick(() => this.pickTheme(t));
    }
    .width('100%');
  }

  private async pickTheme(t: ThemeProfile): Promise<void> {
    if (t.vipOnly && !VipGuard.FREE_PROMOTION && !UserService.getInstance().isVip()) {
      VipGuard.showPremiumPaywall(`${t.name} 主题`);
      return;
    }
    await ThemeManager.set(t.key);
    this.currentKey = t.key;
    promptAction.showToast({ message: `已切换到「${t.name}」` });
  }
}
