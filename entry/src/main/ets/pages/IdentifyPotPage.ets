import { router, promptAction } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';
import { FingerprintService, MatchResult } from '../service/FingerprintService';
import { EmbeddingService } from '../service/EmbeddingService';
import { PotRepository } from '../service/PotRepository';
import { HuJiConst } from '../common/Constants';

@Entry
@Component
struct IdentifyPotPage {
  @State queryImagePath: string = '';
  @State matches: MatchResult[] = [];
  @State loading: boolean = false;
  @State hasQueried: boolean = false;
  @State potCountWithFp: number = 0;
  @State potCountWithEmb: number = 0;
  @State embeddingReady: boolean = false;
  @State stageLabel: string = '';    // 'DINOv2 精匹配' / 'dHash 特征粗匹配'
  @State loadingStage: string = '';  // 识别过程中的阶段文案:粗筛/抽特征/比对/完成
  @State loadingStartTs: number = 0; // 识别开始时间戳,用于显示耗时

  async aboutToAppear(): Promise<void> {
    const pots = PotRepository.getInstance().list();
    this.potCountWithFp = pots.filter(p =>
      p.primaryFingerprint || p.fingerprint || (p.photos && p.photos.length > 0)
    ).length;
    this.potCountWithEmb = pots.filter(p =>
      p.embeddings && p.embeddings.length > 0
    ).length;

    // 加载 DINOv2 特征模型(纯底款架构,不需要分割模型)
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      this.embeddingReady = await EmbeddingService.getInstance().init(ctx);
    } catch (_) {
      this.embeddingReady = false;
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // ===== 主内容 =====
      Column() {
        Row().height(44);
        HuJiNavBar({ title: '壶藏识别' });

        Scroll() {
          Column() {
            // 说明
            this.InfoCard();

            // 拍照区
            this.PhotoArea();

            // 识别按钮
            Button(this.loading ? '识别中…' : '开始识别')
              .width('92%')
              .height(48)
              .fontSize(HuJiSize.FONT_BODY_L)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.TEXT_INVERSE)
              .backgroundColor(this.queryImagePath ? HuJiColor.BRAND_ACCENT : HuJiColor.BRAND_DARK)
              .borderRadius(24)
              .margin({ top: HuJiSize.SPACE_L })
              .enabled(!!this.queryImagePath && !this.loading)
              .onClick(() => this.doIdentify());

            // 识别结果
            if (this.hasQueried) {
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

      // ===== 加载遮罩(识别中) =====
      // ArkUI LoadingProgress 由渲染线程驱动,JS 主线程 block 时仍然持续旋转
      if (this.loading) {
        this.LoadingOverlay();
      }
    }
    .width('100%')
    .height('100%');
  }

  @Builder
  LoadingOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      // 全屏半透明背景
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#CC000000');

      // 居中加载卡
      Column() {
        LoadingProgress()
          .width(48)
          .height(48)
          .color(HuJiColor.BRAND_ACCENT);

        Text(this.loadingStage || '识别中…')
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .margin({ top: HuJiSize.SPACE_M });

        Text('DINOv2 特征提取耗时 3-5 秒\n请稍候')
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .opacity(0.8)
          .lineHeight(16)
          .textAlign(TextAlign.Center)
          .margin({ top: 8 });
      }
      .width(220)
      .padding(HuJiSize.SPACE_XL)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L)
      .border({ width: 0.5, color: HuJiColor.BRAND_DARK })
      .alignItems(HorizontalAlign.Center);
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Block);  // 拦截所有触摸,防止用户乱点
  }

  @Builder
  InfoCard() {
    Column() {
      Row() {
        Text('✦')
          .fontSize(20)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .margin({ right: 10 });
        Text('壶指纹识别')
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
      }
      Text('拍摄壶底款特写即可识别\nDINOv2 特征精匹配 · 个人藏品档案')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .lineHeight(20)
        .margin({ top: HuJiSize.SPACE_S });
      Row() {
        Text(`已建立特征码:${this.potCountWithFp} 把`)
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY);
        Blank().layoutWeight(1);
        Text(this.embeddingReady
          ? `底款指纹 ${this.potCountWithEmb} 把`
          : '纯哈希模式')
          .fontSize(10)
          .fontColor(this.embeddingReady ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY);
      }
      .width('100%')
      .margin({ top: HuJiSize.SPACE_S });
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  PhotoArea() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.queryImagePath) {
        Image(this.queryImagePath)
          .width('100%')
          .height(280)
          .borderRadius(HuJiSize.RADIUS_L)
          .objectFit(ImageFit.Cover);
        Text('重新选择')
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor('#FFFFFF')
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(16)
          .backgroundColor('#80000000')
          .position({ x: '70%', y: '85%' })
          .onClick(() => {
            this.queryImagePath = '';
            this.matches = [];
            this.hasQueried = false;
          });
      } else {
        Column() {
          Text('◉')
            .fontSize(56)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.7);
          Text('拍摄或选择壶底款照片')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .margin({ top: HuJiSize.SPACE_S });
          Text('距离 5-10 cm · 正对底款刻字 · 自然光')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: 4 });
        }
        .width('100%')
        .height(280)
        .justifyContent(FlexAlign.Center)
        .borderRadius(HuJiSize.RADIUS_L)
        .backgroundColor(HuJiColor.SURFACE)
        .border({ width: 1.5, color: HuJiColor.BRAND_DARK, style: BorderStyle.Dashed });
      }
    }
    .width('92%')
    .margin({ top: HuJiSize.SPACE_L })
    .onClick(() => {
      if (!this.queryImagePath) this.pickImage();
    });
  }

  @Builder
  ResultSection() {
    Column() {
      Row() {
        Text(`识别结果 (TOP ${this.matches.length})`)
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .layoutWeight(1);
        if (this.stageLabel) {
          Text(this.stageLabel)
            .fontSize(9)
            .fontColor(this.stageLabel.indexOf('深度') >= 0
              ? HuJiColor.BRAND_ACCENT
              : HuJiColor.TEXT_TERTIARY)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(10)
            .border({
              width: 0.5,
              color: this.stageLabel.indexOf('深度') >= 0
                ? HuJiColor.BRAND_ACCENT
                : HuJiColor.DIVIDER
            });
        }
      }
      .width('100%')
      .margin({ top: HuJiSize.SPACE_XXXL, bottom: HuJiSize.SPACE_M });

      if (this.matches.length === 0) {
        Column() {
          Text('○')
            .fontSize(48)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .opacity(0.4);
          Text('未找到匹配的壶')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: HuJiSize.SPACE_S });
          Text('请确保要识别的壶已录入壶柜并有封面照片')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .opacity(0.6)
            .margin({ top: 4 });
        }
        .width('92%')
        .alignSelf(ItemAlign.Center)
        .padding(HuJiSize.SPACE_XXL)
        .alignItems(HorizontalAlign.Center);
      } else {
        ForEach(this.matches, (m: MatchResult, idx: number) => {
          this.MatchCard(m, idx);
        }, (m: MatchResult, idx: number) => `m-${idx}-${m.pot.id}`);
      }
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .alignItems(HorizontalAlign.Start);
  }

  @Builder
  MatchCard(m: MatchResult, idx: number) {
    Row() {
      // 缩略封面
      Stack() {
        PotCoverPlaceholder({
          name: m.pot.name,
          shape: m.pot.shape,
          clay: m.pot.clay,
          coverPath: m.pot.coverPath,
          coverHeight: 88,
          radius: HuJiSize.RADIUS_M,
          showLabel: false,
        });
      }
      .width(88)
      .height(88);

      // 信息
      Column() {
        Row() {
          Text(`#${idx + 1}`)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .margin({ right: 8 });
          Text(m.pot.name)
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .layoutWeight(1);
        }
        Text(`${m.pot.shape || '-'} · ${m.pot.clay || '-'}`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 4 });

        // 相似度进度条
        Row() {
          Column() {
            Row()
              .width(`${m.similarity}%`)
              .height(6)
              .backgroundColor(this.simColor(m.similarity))
              .borderRadius(3);
          }
          .width('60%')
          .height(6)
          .backgroundColor(HuJiColor.BG_SECONDARY)
          .borderRadius(3)
          .alignItems(HorizontalAlign.Start);

          Text(`${m.similarity}%`)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(this.simColor(m.similarity))
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .margin({ left: 8 });

          Text(this.simLabel(m.similarity))
            .fontSize(10)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ left: 6 });
        }
        .margin({ top: HuJiSize.SPACE_S })
        .width('100%');
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: HuJiSize.SPACE_M });

      Text('›')
        .fontSize(20)
        .fontColor(HuJiColor.TEXT_TERTIARY);
    }
    .width('100%')
    .padding(HuJiSize.SPACE_M)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ bottom: HuJiSize.SPACE_S })
    .onClick(() => {
      router.pushUrl({
        url: HuJiConst.ROUTE_DETAIL,
        params: { potId: m.pot.id }
      });
    });
  }

  private simColor(sim: number): string {
    if (sim >= 90) return HuJiColor.SUCCESS;
    if (sim >= 75) return HuJiColor.WARNING;
    return HuJiColor.TEXT_TERTIARY;
  }

  private simLabel(sim: number): string {
    if (sim >= 95) return '几乎确定';
    if (sim >= 85) return '高度相似';
    if (sim >= 70) return '可能是';
    return '差异较大';
  }

  private async pickImage(): Promise<void> {
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = 1;
      const result = await picker.select(opts);
      if (result?.photoUris?.length > 0) {
        const srcUri = result.photoUris[0];
        this.queryImagePath = await this.copyToSandbox(srcUri);
        this.hasQueried = false;
        this.matches = [];
      }
    } catch (e) {
      promptAction.showToast({ message: '选择图片失败' });
    }
  }

  private async copyToSandbox(srcUri: string): Promise<string> {
    const ctx = getContext(this) as common.UIAbilityContext;
    const targetDir = `${ctx.tempDir}/identify`;
    try { fs.mkdirSync(targetDir, true); } catch (_) {}
    const targetPath = `${targetDir}/query_${Date.now()}.jpg`;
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
    if (this.loading || !this.queryImagePath) return;
    this.loading = true;
    this.hasQueried = false;
    this.loadingStage = '准备中…';
    this.loadingStartTs = Date.now();

    // 让 UI 先有一帧时间渲染 loading 遮罩
    await new Promise<void>(resolve => setTimeout(resolve, 16));

    try {
      const allPots = PotRepository.getInstance().list();
      const withFp = allPots.filter(p =>
        p.primaryFingerprint || p.fingerprint || (p.photos && p.photos.length > 0)
      );
      if (withFp.length === 0) {
        promptAction.showToast({ message: '壶柜里还没有任何建立了指纹的壶' });
        this.loading = false;
        return;
      }

      // 二级匹配 pipeline,带 stage 进度回调
      // 注:DINOv2 predict 的 3-5 秒同步 block 无法打断,但 LoadingProgress
      // 由渲染线程驱动,转圈动画保持活跃;stage 文字在 yield 点更新
      this.matches = await FingerprintService.getInstance().findBestTwoStage(
        this.queryImagePath,
        withFp,
        3,
        async (stage: string) => {
          this.loadingStage = stage;
          await new Promise<void>(resolve => setTimeout(resolve, 0));
        }
      );

      if (this.matches.length > 0 && this.matches[0].stage === 'embedding') {
        this.stageLabel = 'DINOv2 特征精匹配';
      } else {
        this.stageLabel = 'dHash 特征粗匹配';
      }
      this.hasQueried = true;

      const elapsed = ((Date.now() - this.loadingStartTs) / 1000).toFixed(1);
      this.loadingStage = `完成 · ${elapsed} 秒`;
      // 完成态短暂停留让用户看到
      await new Promise<void>(resolve => setTimeout(resolve, 400));
    } catch (e) {
      promptAction.showToast({ message: `识别失败：${(e as Error).message}` });
    } finally {
      this.loading = false;
      this.loadingStage = '';
    }
  }
}
