/**
 * 底款拍摄引导页
 *
 * 流程:
 *   1. 引导页：展示拍摄要求 + 示意图 → 用户点击拍照/选图
 *   2. 审核页：照片上叠加引导框 → 用户确认印章位置和大小
 *      - 合适 → 返回照片
 *      - 不合适 → 重拍
 */

import { router, promptAction } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { cameraPicker } from '@kit.CameraKit';
import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';

@Entry
@Component
struct SealCapturePage {
  /** 当前阶段: guide=引导, review=审核 */
  @State stage: string = 'guide';
  @State photoUri: string = '';

  build() {
    Column() {
      HuJiNavBar({ title: '底款拍摄' });

      if (this.stage === 'guide') {
        this.GuideView();
      } else {
        this.ReviewView();
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }

  // ─── 引导页 ───

  @Builder
  GuideView() {
    Column() {
      Column() {
        Text('◈ 底款拍摄指南')
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .margin({ bottom: HuJiSize.SPACE_M });

        // 示意取景框
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width('100%')
            .height(260)
            .borderRadius(HuJiSize.RADIUS_L)
            .backgroundColor('#1A1A1A');

          // 引导方框
          Column()
            .width(160)
            .height(160)
            .borderRadius(6)
            .border({ width: 2, color: HuJiColor.BRAND_ACCENT, style: BorderStyle.Dashed });

          // 中心十字
          Column().width(24).height(1).backgroundColor('#66C4A265');
          Column().width(1).height(24).backgroundColor('#66C4A265');

          Text('印章放这里')
            .fontSize(11)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.8)
            .position({ x: '50%', y: '50%' })
            .translate({ x: -33, y: 76 });

          // 距离标注
          Row() {
            Text('|').fontSize(10).fontColor('#888');
            Text(' 10~15cm ').fontSize(10).fontColor('#AAA');
            Text('|').fontSize(10).fontColor('#888');
          }
          .position({ x: '50%', y: '50%' })
          .translate({ x: -38, y: -100 });
        }
        .width('100%')
        .height(260)
        .margin({ bottom: HuJiSize.SPACE_L });

        // 拍摄要点
        this.TipRow(1, '壶底朝上，印章对准中心方框');
        this.TipRow(2, '保持 10~15cm，让印章填满方框');
        this.TipRow(3, '正对拍摄，避免倾斜');
        this.TipRow(4, '柔和光线，避免强光反射');
        this.TipRow(5, '多拍 2~3 张，提高识别率');
      }
      .padding(HuJiSize.SPACE_L)
      .layoutWeight(1);

      // 底部按钮
      Column() {
        Button('打开相机拍摄')
          .width('100%')
          .height(48)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor('#FFFFFF')
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .borderRadius(HuJiSize.RADIUS_M)
          .onClick(() => this.openCamera());

        Button('从相册选择')
          .width('100%')
          .height(44)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .backgroundColor('transparent')
          .border({ width: 1, color: HuJiColor.BRAND_ACCENT })
          .borderRadius(HuJiSize.RADIUS_M)
          .margin({ top: HuJiSize.SPACE_M })
          .onClick(() => this.pickFromGallery());
      }
      .padding({
        left: HuJiSize.SPACE_L,
        right: HuJiSize.SPACE_L,
        bottom: HuJiSize.SPACE_XL,
      });
    }
    .layoutWeight(1);
  }

  @Builder
  TipRow(num: number, text: string) {
    Row() {
      Text(num.toString())
        .fontSize(11)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .width(18)
        .height(18)
        .textAlign(TextAlign.Center)
        .borderRadius(9)
        .border({ width: 1, color: HuJiColor.BRAND_ACCENT })
        .margin({ right: HuJiSize.SPACE_S });
      Text(text)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .layoutWeight(1);
    }
    .width('100%')
    .margin({ bottom: 8 });
  }

  // ─── 审核页：照片 + 引导框叠加 ───

  @Builder
  ReviewView() {
    Column() {
      // 照片 + 叠加引导框
      Stack({ alignContent: Alignment.Center }) {
        Image(this.photoUri)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Contain)
          .borderRadius(HuJiSize.RADIUS_L);

        // 叠加引导框（半透明）
        Column()
          .width('45%')
          .aspectRatio(1)
          .borderRadius(6)
          .border({ width: 2, color: '#88C4A265', style: BorderStyle.Dashed });

        // 中心十字
        Column().width(20).height(1).backgroundColor('#44C4A265');
        Column().width(1).height(20).backgroundColor('#44C4A265');
      }
      .width('100%')
      .layoutWeight(1)
      .padding(HuJiSize.SPACE_M)
      .backgroundColor('#0A0A0A');

      // 提示文字
      Text('请确认：印章是否在方框内且大小合适？')
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .textAlign(TextAlign.Center)
        .margin({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_S });

      Text('印章应大致填满虚线框，且正对拍摄')
        .fontSize(12)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .textAlign(TextAlign.Center)
        .margin({ bottom: HuJiSize.SPACE_L });

      // 按钮区
      Row() {
        // 重拍
        Button('重新拍摄')
          .layoutWeight(1)
          .height(44)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .backgroundColor(HuJiColor.SURFACE)
          .borderRadius(HuJiSize.RADIUS_M)
          .margin({ right: HuJiSize.SPACE_M })
          .onClick(() => {
            this.photoUri = '';
            this.stage = 'guide';
          });

        // 确认使用
        Button('确认使用')
          .layoutWeight(1)
          .height(44)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor('#FFFFFF')
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .borderRadius(HuJiSize.RADIUS_M)
          .onClick(() => {
            AppStorage.setOrCreate<string>('sealCaptureResult', this.photoUri);
            router.back();
          });
      }
      .width('100%')
      .padding({
        left: HuJiSize.SPACE_L,
        right: HuJiSize.SPACE_L,
        bottom: HuJiSize.SPACE_XL,
      });
    }
    .layoutWeight(1);
  }

  // ─── 操作 ───

  private async openCamera(): Promise<void> {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const pickerProfile: cameraPicker.PickerProfile = {
        cameraPosition: 0,
      };
      const result = await cameraPicker.pick(ctx,
        [cameraPicker.PickerMediaType.PHOTO], pickerProfile);
      if (result && result.resultUri) {
        this.photoUri = result.resultUri;
        this.stage = 'review';
      }
    } catch (e) {
      promptAction.showToast({ message: '相机打开失败，请从相册选择' });
    }
  }

  private async pickFromGallery(): Promise<void> {
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = 1;
      const result = await picker.select(opts);
      if (result && result.photoUris && result.photoUris.length > 0) {
        this.photoUri = result.photoUris[0];
        this.stage = 'review';
      }
    } catch (e) {
      promptAction.showToast({ message: '选择图片失败' });
    }
  }
}
