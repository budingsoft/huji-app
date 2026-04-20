import { router, promptAction } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { POT_SHAPES, POT_CLAYS } from '../common/Constants';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { AIPotService, AIPotResult } from '../service/AIPotService';

@Entry
@Component
struct AIPotPage {
  @State imagePath: string = '';
  @State loading: boolean = false;
  @State loadingText: string = '';
  @State result: AIPotResult | null = null;
  @State errorMsg: string = '';

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: 'AI 识壶' });

      Scroll() {
        Column() {
          if (!this.result) {
            // 拍照/选图阶段
            this.UploadSection();
          } else {
            // 结果展示
            this.ResultSection();
          }

          Row().height(80);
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

  // ===================== 上传区 =====================

  @Builder
  UploadSection() {
    Column() {
      // AI 图标
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(80)
          .height(80)
          .borderRadius(40)
          .linearGradient({
            angle: 135,
            colors: [['#B8743D', 0], ['#5C3220', 1]]
          })
          .opacity(0.3);
        Text('⬡')
          .fontSize(40)
          .fontColor(HuJiColor.BRAND_ACCENT);
      }
      .margin({ top: HuJiSize.SPACE_XXXL });

      Text('AI 智能识壶')
        .fontSize(HuJiSize.FONT_TITLE_M)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_L });

      Text('拍一张照片，AI 帮你鉴别器型、泥料、估价')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ top: HuJiSize.SPACE_S });

      // 图片区
      Stack({ alignContent: Alignment.Center }) {
        if (this.imagePath) {
          Image(this.imagePath)
            .width('100%')
            .height(300)
            .borderRadius(HuJiSize.RADIUS_L)
            .objectFit(ImageFit.Cover);
          // 重新选择按钮
          Text('重新选择')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor('#FFFFFF')
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .borderRadius(16)
            .backgroundColor('#80000000')
            .position({ x: '70%', y: '85%' })
            .onClick(() => {
              this.imagePath = '';
              this.errorMsg = '';
            });
        } else {
          Column() {
            Text('◉')
              .fontSize(56)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .opacity(0.7);
            Text('点击选择或拍摄紫砂壶照片')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontColor(HuJiColor.TEXT_SECONDARY)
              .margin({ top: HuJiSize.SPACE_S });
            Text('正面拍摄、光线充足效果最佳')
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .margin({ top: 4 });
          }
          .width('100%')
          .height(300)
          .justifyContent(FlexAlign.Center)
          .borderRadius(HuJiSize.RADIUS_L)
          .backgroundColor(HuJiColor.SURFACE)
          .border({ width: 1.5, color: HuJiColor.BRAND_DARK, style: BorderStyle.Dashed });
        }
      }
      .width('92%')
      .margin({ top: HuJiSize.SPACE_XXL })
      .onClick(() => {
        if (!this.imagePath) this.pickImage();
      });

      // 错误提示
      if (this.errorMsg) {
        Text(this.errorMsg)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.ERROR)
          .margin({ top: HuJiSize.SPACE_M });
      }

      // 识别按钮
      Button(this.loading ? this.loadingText : '开始识别')
        .width('92%')
        .height(48)
        .fontSize(HuJiSize.FONT_BODY_L)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_INVERSE)
        .backgroundColor(this.imagePath ? HuJiColor.BRAND_ACCENT : HuJiColor.BRAND_DARK)
        .borderRadius(24)
        .margin({ top: HuJiSize.SPACE_XXL })
        .enabled(!!this.imagePath && !this.loading)
        .onClick(() => this.doIdentify());

      // 说明
      Column() {
        this.TipRow('◈', '支持识别 22 种经典器型');
        this.TipRow('☵', '推断泥料、工艺、估价区间');
        this.TipRow('✦', '给出适泡茶类和养壶建议');
      }
      .width('92%')
      .margin({ top: HuJiSize.SPACE_XXXL })
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L);
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center);
  }

  @Builder
  TipRow(icon: string, text: string) {
    Row() {
      Text(icon)
        .fontSize(16)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .width(28);
      Text(text)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_SECONDARY);
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 });
  }

  // ===================== 结果区 =====================

  @Builder
  ResultSection() {
    Column() {
      // 照片缩略
      if (this.imagePath) {
        Image(this.imagePath)
          .width('92%')
          .height(200)
          .borderRadius(HuJiSize.RADIUS_L)
          .objectFit(ImageFit.Cover)
          .margin({ top: HuJiSize.SPACE_L });
      }

      // 主结果卡
      Column() {
        // 器型 + 泥料
        Row() {
          this.MainTag(this.result!.shape, '器型', this.result!.shapeConfidence);
          Column().width(HuJiSize.SPACE_M);
          this.MainTag(this.result!.clay, '泥料', this.result!.clayConfidence);
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .margin({ top: HuJiSize.SPACE_L });

        // 综合点评
        Text(this.result!.summary)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .textAlign(TextAlign.Center)
          .lineHeight(22)
          .margin({ top: HuJiSize.SPACE_L })
          .padding({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
      }
      .width('92%')
      .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_XL })
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L)
      .alignItems(HorizontalAlign.Center)
      .margin({ top: HuJiSize.SPACE_L });

      // 详细信息
      Column() {
        this.DetailRow('估计容量', this.result!.capacity);
        Divider().color(HuJiColor.DIVIDER);
        this.DetailRow('估价区间', this.result!.priceRange);
        Divider().color(HuJiColor.DIVIDER);
        this.DetailRow('年代风格', this.result!.era);
        Divider().color(HuJiColor.DIVIDER);
        this.DetailRow('工艺判断', this.result!.craftsmanship);
        Divider().color(HuJiColor.DIVIDER);
        this.DetailRow('适泡茶类', this.result!.teaSuggestion);
        Divider().color(HuJiColor.DIVIDER);
        this.DetailRow('养壶建议', this.result!.careTip);
      }
      .width('92%')
      .padding({ top: HuJiSize.SPACE_S, bottom: HuJiSize.SPACE_S })
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L)
      .margin({ top: HuJiSize.SPACE_M });

      // 操作按钮
      Row() {
        // 录入壶藏
        Button('录入壶藏')
          .layoutWeight(1)
          .height(48)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_INVERSE)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .borderRadius(24)
          .onClick(() => this.addToCabinet());

        Column().width(12);

        // 重新识别
        Button('重新识别')
          .layoutWeight(1)
          .height(48)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .backgroundColor('transparent')
          .borderWidth(1)
          .borderColor(HuJiColor.BRAND_ACCENT)
          .borderRadius(24)
          .onClick(() => {
            this.result = null;
            this.imagePath = '';
            this.errorMsg = '';
          });
      }
      .width('92%')
      .margin({ top: HuJiSize.SPACE_XXL });

      Text('AI 识别结果仅供参考，不构成专业鉴定意见')
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .opacity(0.6)
        .margin({ top: HuJiSize.SPACE_M });
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center);
  }

  @Builder
  MainTag(value: string, label: string, confidence: string) {
    Column() {
      Text(value)
        .fontSize(HuJiSize.FONT_TITLE_M)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(HuJiColor.BRAND_ACCENT);
      Row() {
        Text(label)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY);
        if (confidence && confidence !== '—') {
          Text(` · 置信度${confidence}`)
            .fontSize(10)
            .fontColor(confidence === '高' ? HuJiColor.SUCCESS :
            confidence === '中' ? HuJiColor.WARNING : HuJiColor.TEXT_TERTIARY);
        }
      }
      .margin({ top: 4 });
    }
    .alignItems(HorizontalAlign.Center)
    .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL });
  }

  @Builder
  DetailRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .width(80);
      Text(value)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1)
        .textAlign(TextAlign.End);
    }
    .width('100%')
    .padding({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L, top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });
  }

  // ===================== 业务方法 =====================

  private async pickImage(): Promise<void> {
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = 1;
      const result = await picker.select(opts);
      if (result?.photoUris?.length > 0) {
        const srcUri = result.photoUris[0];
        this.imagePath = await this.copyToSandbox(srcUri);
        this.errorMsg = '';
      }
    } catch (e) {
      this.errorMsg = `选择图片失败：${(e as Error).message || '未知错误'}`;
    }
  }

  private async copyToSandbox(srcUri: string): Promise<string> {
    const ctx = getContext(this) as common.UIAbilityContext;
    const targetDir = `${ctx.tempDir}/ai_pot`;
    try { fs.mkdirSync(targetDir, true); } catch (_) {}
    const targetPath = `${targetDir}/input_${Date.now()}.jpg`;
    const srcFile = await fs.open(srcUri, fs.OpenMode.READ_ONLY);
    const dstFile = await fs.open(targetPath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE);
    try {
      await fs.copyFile(srcFile.fd, dstFile.fd);
    } finally {
      await fs.close(srcFile);
      await fs.close(dstFile);
    }
    return 'file://' + targetPath;
  }

  private async doIdentify(): Promise<void> {
    if (!AIPotService.getInstance().isConfigured()) {
      this.errorMsg = 'AI 服务未配置 API Key，请在设置中配置';
      return;
    }

    this.loading = true;
    this.loadingText = 'AI 分析中…';
    this.errorMsg = '';

    try {
      this.loadingText = '正在识别器型…';
      this.result = await AIPotService.getInstance().identify(this.imagePath);
    } catch (e) {
      const errMsg = (e as Record<string, Object>)['message'] as string || '请检查网络';
      this.errorMsg = `识别失败：${errMsg}`;
    } finally {
      this.loading = false;
      this.loadingText = '';
    }
  }

  /** 将识别结果带入新增壶页面 */
  private addToCabinet(): void {
    if (!this.result) return;
    if (this.result.shape === '非紫砂壶') {
      promptAction.showToast({ message: '照片不是紫砂壶，无法录入' });
      return;
    }

    // 器型归一化：AI 返回"仿古" → 匹配枚举里的"仿古"
    const normalizedShape = this.normalizeShape(this.result.shape);
    // 泥料归一化：AI 返回"紫泥" → 匹配枚举里的"原矿紫泥"
    const normalizedClay = this.normalizeClay(this.result.clay);
    // 容量提取数字（"约200ml" → "200"）
    const capacity = this.result.capacity?.replace(/[^\d]/g, '') || '';

    // 组装备注：把 AI 分析结果作为备注文本
    const noteParts: string[] = [];
    noteParts.push('【AI 识别结果】');
    if (this.result.summary) noteParts.push(this.result.summary);
    if (this.result.era) noteParts.push(`年代：${this.result.era}`);
    if (this.result.craftsmanship) noteParts.push(`工艺：${this.result.craftsmanship}`);
    if (this.result.priceRange) noteParts.push(`估价：${this.result.priceRange}`);
    if (this.result.teaSuggestion) noteParts.push(`适泡：${this.result.teaSuggestion}`);
    if (this.result.careTip) noteParts.push(`养护：${this.result.careTip}`);
    const aiNote = noteParts.join('\n');

    router.pushUrl({
      url: 'pages/AddPotPage',
      params: {
        aiShape: normalizedShape,
        aiClay: normalizedClay,
        aiCapacity: capacity,
        aiCover: this.imagePath,    // 带上照片作为封面
        aiNote: aiNote,             // AI 分析写入备注
      }
    });
  }

  /** 把 AI 返回的器型对齐到 POT_SHAPES 枚举 */
  private normalizeShape(aiShape: string): string {
    if (!aiShape) return '';
    const clean = aiShape.replace(/壶$/, '').trim();
    // 精确匹配
    for (const s of POT_SHAPES) {
      if (s === clean || s === aiShape) return s;
    }
    // 包含匹配（AI 可能返回"仿古壶型"这种带后缀的）
    for (const s of POT_SHAPES) {
      if (clean.indexOf(s) >= 0 || aiShape.indexOf(s) >= 0) return s;
    }
    return '其他';
  }

  /** 把 AI 返回的泥料对齐到 POT_CLAYS 枚举 */
  private normalizeClay(aiClay: string): string {
    if (!aiClay || aiClay === '—') return '';
    // 精确匹配
    for (const c of POT_CLAYS) {
      if (c === aiClay) return c;
    }
    // 包含匹配：AI "紫泥" → "原矿紫泥"
    for (const c of POT_CLAYS) {
      if (c.indexOf(aiClay) >= 0 || aiClay.indexOf(c) >= 0) return c;
    }
    // 模糊匹配：按泥料大类
    if (aiClay.indexOf('紫') >= 0) return '原矿紫泥';
    if (aiClay.indexOf('段') >= 0) return '老段泥';
    if (aiClay.indexOf('朱') >= 0 || aiClay.indexOf('红') >= 0) return '朱泥';
    if (aiClay.indexOf('绿') >= 0) return '本山绿泥';
    return '其他';
  }
}
