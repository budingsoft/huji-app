import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';
import { HuJiNavBar } from '../components/HuJiNavBar';

@Entry
@Component
struct AboutPage {
  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '关于壶记' });

      Scroll() {
        Column() {
          // Logo
          Column() {
            Stack({ alignContent: Alignment.Center }) {
              Column()
                .width(120)
                .height(120)
                .borderRadius(28)
                .linearGradient({
                  angle: 135,
                  colors: [['#B8743D', 0], ['#5C3220', 1]]
                });
              Text('壶')
                .fontSize(64)
                .fontWeight(HuJiFont.WEIGHT_BOLD)
                .fontColor(HuJiColor.BRAND_ACCENT);
            }
            Text(HuJiConst.APP_NAME)
              .fontSize(HuJiSize.FONT_TITLE_M)
              .fontWeight(HuJiFont.WEIGHT_BOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .margin({ top: HuJiSize.SPACE_L });
            Text('v' + HuJiConst.APP_VERSION)
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .margin({ top: 4 });
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .padding({ top: HuJiSize.SPACE_HUGE });

          // 介绍
          Column() {
            Text('壶记')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .margin({ bottom: HuJiSize.SPACE_S });
            Text('壶记是一款专注紫砂养壶记录的鸿蒙原生应用。我们相信,每一把紫砂壶都值得被认真对待,每一次养护都值得被记录。\n\n通过简洁的时间轴和真实的影像,陪伴你与紫砂的相遇、相识、相知。')
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .lineHeight(28);
          }
          .alignItems(HorizontalAlign.Start)
          .width('92%')
          .padding(HuJiSize.SPACE_L)
          .backgroundColor(HuJiColor.SURFACE)
          .borderRadius(HuJiSize.RADIUS_L)
          .alignSelf(ItemAlign.Center)
          .margin({ top: HuJiSize.SPACE_HUGE });

          // 功能导览入口
          Row() {
            Text('▷')
              .fontSize(18)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .margin({ right: 12 });
            Column() {
              Text('功能导览')
                .fontSize(HuJiSize.FONT_BODY_L)
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .fontColor(HuJiColor.TEXT_PRIMARY);
              Text('七分钟了解壶记全部功能')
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
          .width('92%')
          .padding(HuJiSize.SPACE_L)
          .backgroundColor('#33B8743D')
          .borderRadius(HuJiSize.RADIUS_L)
          .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
          .alignSelf(ItemAlign.Center)
          .margin({ top: HuJiSize.SPACE_M })
          .onClick(() => {
            router.pushUrl({ url: 'pages/FeatureTourPage' });
          });

          // 鸿蒙特性
          Column() {
            Text('鸿蒙原生 · 多端协同')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .margin({ bottom: HuJiSize.SPACE_S });
            Text('· 桌面卡片一键打卡\n· 平板大屏鉴赏画廊\n· 手机/平板/智慧屏数据互通\n· 端侧 AI 影像处理,数据不出端')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .lineHeight(26);
          }
          .alignItems(HorizontalAlign.Start)
          .width('92%')
          .padding(HuJiSize.SPACE_L)
          .backgroundColor(HuJiColor.SURFACE)
          .borderRadius(HuJiSize.RADIUS_L)
          .alignSelf(ItemAlign.Center)
          .margin({ top: HuJiSize.SPACE_M });

          // 致谢
          Column() {
            Text('致敬每一位惜壶之人')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .opacity(0.6);
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .padding({ top: HuJiSize.SPACE_HUGE, bottom: HuJiSize.SPACE_HUGE });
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
}
