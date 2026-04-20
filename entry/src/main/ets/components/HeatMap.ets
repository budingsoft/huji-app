import { HuJiColor, HuJiSize } from '../common/Theme';

/**
 * 打卡热力图(单行,最近 N 天)
 */
@Component
export struct HeatMap {
  @Prop matrix: number[] = [];
  @Prop cellSize: number = 14;

  build() {
    Row({ space: 6 }) {
      ForEach(this.matrix, (v: number, idx: number) => {
        Column()
          .width(this.cellSize)
          .height(this.cellSize)
          .borderRadius(3)
          .backgroundColor(v === 1 ? HuJiColor.BRAND_PRIMARY : HuJiColor.SURFACE_ELEVATED);
      }, (item: number, idx: number) => `${idx}-${item}`);
    }
  }
}
