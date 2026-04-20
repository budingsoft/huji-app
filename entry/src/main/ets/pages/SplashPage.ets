import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';

@Entry
@Component
struct SplashPage {
  @State opacityVal: number = 0;
  @State scaleVal: number = 0.85;

  aboutToAppear(): void {
    animateTo({ duration: 800, curve: Curve.EaseOut }, () => {
      this.opacityVal = 1;
      this.scaleVal = 1;
    });
    setTimeout(() => {
      // 若冷启动携带了 huji:// 二维码深链，直接打开对应壶详情
      const pendingPotId = AppStorage.get<string>('pendingDeepLinkPotId') || '';
      if (pendingPotId) {
        AppStorage.set('pendingDeepLinkPotId', '');
        router.replaceUrl({ url: HuJiConst.ROUTE_HOME }, () => {
          router.pushUrl({ url: 'pages/PotDetailPage', params: { potId: pendingPotId } });
        });
        return;
      }
      router.replaceUrl({ url: HuJiConst.ROUTE_HOME });
    }, 1600);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 背景渐变
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 160,
          colors: [['#1A0E08', 0], ['#0F0B08', 0.6], ['#000000', 1]]
        });

      // 装饰圆
      Circle({ width: 400, height: 400 })
        .fill('#00000000')
        .stroke(HuJiColor.BRAND_DARK)
        .strokeWidth(1)
        .opacity(0.4)
        .position({ x: '50%', y: '40%' })
        .translate({ x: -200, y: -200 });

      Circle({ width: 280, height: 280 })
        .fill('#00000000')
        .stroke(HuJiColor.BRAND_PRIMARY)
        .strokeWidth(0.6)
        .opacity(0.3)
        .position({ x: '50%', y: '40%' })
        .translate({ x: -140, y: -140 });

      // Logo + 文字
      Column() {
        Text('壶')
          .fontSize(120)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.95);

        Text('记')
          .fontSize(48)
          .fontWeight(HuJiFont.WEIGHT_REGULAR)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .letterSpacing(8)
          .margin({ top: HuJiSize.SPACE_S });

        Row()
          .width(60)
          .height(1)
          .backgroundColor(HuJiColor.BRAND_PRIMARY)
          .opacity(0.6)
          .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_L });

        Text(HuJiConst.APP_SLOGAN)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .opacity(0.8)
          .letterSpacing(1);
      }
      .opacity(this.opacityVal)
      .scale({ x: this.scaleVal, y: this.scaleVal });

      // 底部版本
      Column() {
        Text('壶记 · v' + HuJiConst.APP_VERSION)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .opacity(0.6);
      }
      .position({ x: 0, y: '92%' })
      .width('100%')
      .alignItems(HorizontalAlign.Center);
    }
    .width('100%')
    .height('100%');
  }
}
