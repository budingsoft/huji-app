import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';

/**
 * 紫砂壶占位封面
 * 由于不依赖真实图片素材,使用纯渐变 + 中文壶名首字制造高级中式视觉
 */
@Component
export struct PotCoverPlaceholder {
  @Prop name: string = '';
  @Prop shape: string = '';
  @Prop clay: string = '';
  @Prop coverPath: string = '';   // 真实封面图路径（file:// 或空）
  @Prop radius: number = HuJiSize.RADIUS_L;
  @Prop coverHeight: number = 200;
  @Prop showLabel: boolean = true;
  @Prop contain: boolean = false;   // true 时使用 ImageFit.Contain,避免裁剪真实封面(壶柜网格使用)

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.coverPath) {
        // 有真实封面图 → 展示图片
        Image(this.coverPath)
          .width('100%')
          .height(this.coverHeight)
          .borderRadius(this.radius)
          .objectFit(this.contain ? ImageFit.Contain : ImageFit.Cover)
          .backgroundColor(HuJiColor.SURFACE);
      } else {
        // 无封面 → 渐变占位 + 首字
        Column()
          .width('100%')
          .height(this.coverHeight)
          .borderRadius(this.radius)
          .linearGradient({
            angle: 135,
            colors: this.gradientStops()
          });

        Circle({ width: this.coverHeight * 0.6, height: this.coverHeight * 0.6 })
          .fill(HuJiColor.BRAND_DARK)
          .opacity(0.45)
          .position({ x: '20%', y: '15%' });

        Circle({ width: this.coverHeight * 0.85, height: this.coverHeight * 0.85 })
          .fill('#00000000')
          .stroke(HuJiColor.BRAND_ACCENT)
          .strokeWidth(1.2)
          .opacity(0.3)
          .position({ x: '12%', y: '8%' });

        if (this.showLabel) {
          Column() {
            Text(this.firstChar())
              .fontSize(this.coverHeight * 0.32)
              .fontWeight(HuJiFont.WEIGHT_BOLD)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .opacity(0.92);

            if (this.shape) {
              Text(this.shape)
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(HuJiColor.TEXT_SECONDARY)
                .opacity(0.7)
                .margin({ top: 4 });
            }
          }
          .alignItems(HorizontalAlign.Center)
          .justifyContent(FlexAlign.Center);
        }
      }
    }
    .width('100%')
    .height(this.coverHeight)
    .borderRadius(this.radius)
    .clip(true);
  }

  private firstChar(): string {
    if (!this.name || this.name.length === 0) return '壶';
    return this.name.charAt(0);
  }

  private gradientStops(): Array<[ResourceColor, number]> {
    // 不同泥料映射不同色调
    const c = this.clay ?? '';
    if (c.indexOf('朱') >= 0 || c.indexOf('红') >= 0) {
      return [['#7A2A1E', 0], ['#3A140C', 1]];
    }
    if (c.indexOf('段') >= 0 || c.indexOf('黄') >= 0) {
      return [['#8C6531', 0], ['#3A2814', 1]];
    }
    if (c.indexOf('绿') >= 0) {
      return [['#3F4E2F', 0], ['#1A2010', 1]];
    }
    if (c.indexOf('降坡') >= 0) {
      return [['#7A4A28', 0], ['#2C1810', 1]];
    }
    // 默认紫砂
    return [['#5C3220', 0], ['#1A0E08', 1]];
  }
}
