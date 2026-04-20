import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { PotPhoto, POT_PHOTO_ANGLES, PotPhotoAngle } from '../model/PotPhoto';

/**
 * 多角度照片网格组件
 * 5 个角度槽位：正面/底款/俯视/侧面/特写
 * 每个槽位可独立添加/替换/删除
 * 长按已有照片 → 设为封面(★ 徽章)
 */
@Component
export struct PotPhotoGrid {
  @Link photos: PotPhoto[];
  onPickPhoto?: (angleKey: string) => void;
  onDeletePhoto?: (angleKey: string) => void;
  onSetCover?: (angleKey: string) => void;

  build() {
    Column() {
      Row() {
        Text('壶藏照片')
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .layoutWeight(1);
        Text('底款*必拍 · 长按照片设为封面')
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY);
      }
      .width('100%')
      .margin({ bottom: HuJiSize.SPACE_M });

      Grid() {
        ForEach(POT_PHOTO_ANGLES, (def: PotPhotoAngle) => {
          GridItem() {
            this.PhotoSlot(def);
          }
        }, (def: PotPhotoAngle) => 'slot-' + def.key);
      }
      .columnsTemplate('1fr 1fr 1fr')
      .rowsGap(HuJiSize.SPACE_M)
      .columnsGap(HuJiSize.SPACE_M)
      .width('100%');
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start);
  }

  @Builder
  PhotoSlot(def: PotPhotoAngle) {
    Stack({ alignContent: Alignment.TopEnd }) {
      // 照片区
      Stack({ alignContent: Alignment.Center }) {
        if (this.getPhoto(def.key)) {
          Image(this.getPhoto(def.key)!.path)
            .width('100%')
            .height(96)
            .borderRadius(HuJiSize.RADIUS_M)
            .objectFit(ImageFit.Cover);
        } else {
          Column() {
            Text('+')
              .fontSize(32)
              .fontColor(def.required ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
              .opacity(0.7);
            Text(def.label)
              .fontSize(10)
              .fontColor(def.required ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_SECONDARY)
              .margin({ top: 2 });
            if (def.required) {
              Text('必拍')
                .fontSize(9)
                .fontColor(HuJiColor.BRAND_ACCENT);
            } else {
              Text(def.desc)
                .fontSize(9)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis });
            }
          }
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .width('100%')
          .height(96);
        }
      }
      .width('100%')
      .height(96)
      .borderRadius(HuJiSize.RADIUS_M)
      .backgroundColor(HuJiColor.SURFACE)
      .border({
        width: this.isCoverSlot(def.key)
          ? 2
          : (this.getPhoto(def.key) ? 0 : 1),
        color: this.isCoverSlot(def.key)
          ? HuJiColor.BRAND_ACCENT
          : (def.required ? HuJiColor.BRAND_ACCENT : HuJiColor.DIVIDER),
        style: this.getPhoto(def.key) ? BorderStyle.Solid : BorderStyle.Dashed,
      })
      .onClick(() => {
        if (this.onPickPhoto) this.onPickPhoto(def.key);
      })
      .gesture(
        LongPressGesture({ repeat: false, duration: 450 })
          .onAction(() => {
            if (this.getPhoto(def.key) && this.onSetCover) {
              this.onSetCover(def.key);
            }
          })
      );

      // 已有照片时显示删除按钮
      if (this.getPhoto(def.key)) {
        Text('×')
          .fontSize(14)
          .fontColor('#FFFFFF')
          .width(20)
          .height(20)
          .textAlign(TextAlign.Center)
          .borderRadius(10)
          .backgroundColor('#CC000000')
          .margin({ top: 4, right: 4 })
          .onClick(() => {
            if (this.onDeletePhoto) this.onDeletePhoto(def.key);
          });
      }

      // 封面星标(只有当前封面才显示)
      if (this.isCoverSlot(def.key)) {
        Text('★')
          .fontSize(12)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .width(20)
          .height(20)
          .textAlign(TextAlign.Center)
          .borderRadius(10)
          .backgroundColor('#CC1A0E08')
          .border({ width: 0.5, color: HuJiColor.BRAND_ACCENT })
          .position({ x: 4, y: 4 });
      }

      // 角度标签
      if (this.getPhoto(def.key)) {
        Text(def.label)
          .fontSize(9)
          .fontColor('#FFFFFF')
          .padding({ left: 5, right: 5, top: 2, bottom: 2 })
          .borderRadius(4)
          .backgroundColor('#99000000')
          .position({ x: 4, y: 76 });
      }
    }
    .width('100%');
  }

  private getPhoto(angleKey: string): PotPhoto | null {
    for (const p of this.photos) {
      if (p.angle === angleKey) return p;
    }
    return null;
  }

  /** 当前槽位是否为封面 */
  private isCoverSlot(angleKey: string): boolean {
    const p = this.getPhoto(angleKey);
    return p !== null && p.isCover;
  }
}
