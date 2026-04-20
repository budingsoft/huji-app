import { router, promptAction } from '@kit.ArkUI';
import { common, Want, wantConstant } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiUtils } from '../common/Utils';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';
import { Pot } from '../model/Pot';
import { PotRecord } from '../model/Record';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { VipGuard } from '../service/VipGuard';
import { VideoExportService, ExportProgress } from '../service/VideoExportService';

/** BGM 选项 */
interface BgmOption {
  key: string;
  label: string;
  desc: string;
}

const BGM_OPTIONS: BgmOption[] = [
  { key: 'default', label: '涟漪 · 古筝', desc: '古风抒情 · 59秒' },
  { key: 'none', label: '无背景音乐', desc: '仅视频画面' }
];

@Entry
@Component
struct PolishVideoPage {
  // 播放状态
  @State pot: Pot | null = null;
  @State records: PotRecord[] = [];
  @State currentIdx: number = 0;
  @State playing: boolean = false;
  @State opacityVal: number = 1;
  @State scaleVal: number = 1.0;
  @State translateX: number = 0;
  @State translateY: number = 0;
  private timer: number = -1;

  // 导出状态
  @State exporting: boolean = false;
  @State exportProgress: number = 0;
  @State exportMessage: string = '';
  @State exportDone: boolean = false;
  @State lastMp4Path: string = '';

  // BGM 选择
  @State bgmKey: string = 'default';
  @State showBgmPicker: boolean = false;

  aboutToAppear(): void {
    if (!VipGuard.canUsePremium()) {
      VipGuard.showPremiumPaywall('包浆延时回放');
      router.back();
      return;
    }
    const params = router.getParams() as Record<string, string>;
    const potId = params?.potId;
    if (potId) {
      this.pot = PotRepository.getInstance().findById(potId);
      this.records = RecordRepository.getInstance().listByPot(potId).slice().reverse();
      if (this.records.length > 0) this.startPlay();
    }
  }

  aboutToDisappear(): void {
    this.stopPlay();
  }

  build() {
    Stack() {
      // ── 主内容 ──
      Column() {
        Row().height(44);
        HuJiNavBar({ title: '包浆延时' });

        if (!this.pot || this.records.length === 0) {
          this.EmptyView();
        } else {
          Scroll() {
            Column() {
              this.PhotoArea();
              this.PlaybackBar();
              this.InfoSection();
              this.BgmSection();
              this.ActionSection();
            }
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off);
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(HuJiColor.BG_PRIMARY);

      // ── 导出进度蒙层 ──
      if (this.exporting) {
        this.ExportOverlay();
      }

      // ── 导出完成弹窗 ──
      if (this.exportDone) {
        this.ExportDoneOverlay();
      }

      // ── BGM 选择弹窗 ──
      if (this.showBgmPicker) {
        this.BgmPickerOverlay();
      }
    }
    .width('100%')
    .height('100%');
  }

  // ════════════ 空状态 ════════════

  @Builder
  EmptyView() {
    Column() {
      Text('▶').fontSize(60).fontColor(HuJiColor.TEXT_TERTIARY).opacity(0.3);
      Text('该壶还没有打卡照片')
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ top: HuJiSize.SPACE_L });
    }
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center);
  }

  // ════════════ 照片区 ════════════

  @Builder
  PhotoArea() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        if (this.records[this.currentIdx].imagePath) {
          Image(this.records[this.currentIdx].imagePath)
            .width('100%')
            .height(380)
            .borderRadius(HuJiSize.RADIUS_L)
            .objectFit(ImageFit.Cover);
        } else {
          PotCoverPlaceholder({
            name: this.pot!.name,
            shape: this.pot!.shape,
            clay: this.pot!.clay,
            coverHeight: 380,
            radius: HuJiSize.RADIUS_L
          });
        }
      }
      .width('92%')
      .clip(true)
      .borderRadius(HuJiSize.RADIUS_L)
      .opacity(this.opacityVal)
      .scale({ x: this.scaleVal, y: this.scaleVal })
      .translate({ x: this.translateX, y: this.translateY });

      // 日期水印
      Column() {
        Text(HuJiUtils.formatDateDot(this.records[this.currentIdx].createdAt))
          .fontSize(HuJiSize.FONT_TITLE_M)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor('#FFFFFF')
          .opacity(0.95);
        Text(`第 ${this.currentIdx + 1} / ${this.records.length} 天`
          + (this.records[this.currentIdx].tea ? `  ·  ${this.records[this.currentIdx].tea}` : ''))
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor('#FFFFFF')
          .opacity(0.7)
          .margin({ top: 4 });
        if (this.records[this.currentIdx].note) {
          Text(this.records[this.currentIdx].note.length > 20
            ? this.records[this.currentIdx].note.substring(0, 20) + '...'
            : this.records[this.currentIdx].note)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor('#FFFFFF')
            .opacity(0.5)
            .margin({ top: 2 })
            .maxLines(1);
        }
      }
      .padding(HuJiSize.SPACE_L)
      .borderRadius(HuJiSize.RADIUS_M)
      .backgroundColor('#80000000')
      .position({ x: 24, y: 290 });
    }
    .width('100%')
    .margin({ top: HuJiSize.SPACE_L });
  }

  // ════════════ 播放控制条 ════════════

  @Builder
  PlaybackBar() {
    Column() {
      // 进度条
      Stack({ alignContent: Alignment.Start }) {
        Column()
          .width('100%').height(3).borderRadius(1.5)
          .backgroundColor(HuJiColor.SURFACE_ELEVATED);
        Column()
          .width(`${((this.currentIdx + 1) / this.records.length * 100).toFixed(1)}%`)
          .height(3).borderRadius(1.5)
          .linearGradient({ angle: 90, colors: [['#B8743D', 0], ['#D4AF7A', 1]] });
      }
      .width('100%');

      // 播放按钮行
      Row() {
        Text('|◁').fontSize(20).fontColor(HuJiColor.TEXT_SECONDARY)
          .padding(HuJiSize.SPACE_M)
          .onClick(() => this.prev());

        Blank().layoutWeight(1);

        // 帧计数
        Text(`${this.currentIdx + 1} / ${this.records.length}`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY);

        Blank().layoutWeight(1);

        // 播放/暂停按钮
        Row() {
          Text(this.playing ? '❚❚' : '▶')
            .fontSize(18).fontColor(HuJiColor.TEXT_PRIMARY);
        }
        .width(48).height(48)
        .justifyContent(FlexAlign.Center)
        .borderRadius(24)
        .backgroundColor(HuJiColor.BRAND_PRIMARY)
        .onClick(() => {
          if (this.playing) this.stopPlay(); else this.startPlay();
        });

        Blank().layoutWeight(1);

        // 帧计数（镜像位置，占位用）
        Text(`${this.currentIdx + 1} / ${this.records.length}`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(Color.Transparent);

        Blank().layoutWeight(1);

        Text('▷|').fontSize(20).fontColor(HuJiColor.TEXT_SECONDARY)
          .padding(HuJiSize.SPACE_M)
          .onClick(() => this.next());
      }
      .width('100%')
      .margin({ top: HuJiSize.SPACE_M });
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }

  // ════════════ 信息区 ════════════

  @Builder
  InfoSection() {
    Column() {
      Text(this.pot!.name)
        .fontSize(HuJiSize.FONT_TITLE_M)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY);
      Text(`${this.pot!.shape || ''} · ${this.pot!.clay || ''}  ·  共 ${this.records.length} 张影像`)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ top: 4 });
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }

  // ════════════ BGM 选择区 ════════════

  @Builder
  BgmSection() {
    Row() {
      // 音符图标
      Text('♫')
        .fontSize(18)
        .fontColor(HuJiColor.BRAND_ACCENT);

      Column() {
        Text(BGM_OPTIONS.find(o => o.key === this.bgmKey)?.label || '无')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(BGM_OPTIONS.find(o => o.key === this.bgmKey)?.desc || '')
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 2 });
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: HuJiSize.SPACE_M })
      .layoutWeight(1);

      Text('更换')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .padding({ left: 10, right: 10, top: 6, bottom: 6 })
        .borderRadius(12)
        .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
        .onClick(() => { this.showBgmPicker = true; });
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .padding(HuJiSize.SPACE_L)
    .margin({ top: HuJiSize.SPACE_L })
    .borderRadius(HuJiSize.RADIUS_M)
    .backgroundColor(HuJiColor.SURFACE);
  }

  // ════════════ 操作按钮区 ════════════

  @Builder
  ActionSection() {
    Column({ space: 12 }) {
      // 主操作：生成 MP4
      Row() {
        Text('▶  生成包浆延时视频')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
      }
      .width('100%')
      .height(48)
      .justifyContent(FlexAlign.Center)
      .borderRadius(24)
      .linearGradient({ angle: 90, colors: [['#B8743D', 0], ['#D4AF7A', 1]] })
      .onClick(() => this.exportMp4());

      // 次要操作行
      Row({ space: 12 }) {
        Row() {
          Text('⬇  保存照片到相册')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.BRAND_ACCENT);
        }
        .layoutWeight(1)
        .height(40)
        .justifyContent(FlexAlign.Center)
        .borderRadius(20)
        .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
        .onClick(() => this.exportFrames());

        Row() {
          Text('↗  分享照片')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.BRAND_ACCENT);
        }
        .layoutWeight(1)
        .height(40)
        .justifyContent(FlexAlign.Center)
        .borderRadius(20)
        .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
        .onClick(() => this.shareToFriend());
      }
    }
    .width('92%')
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_XL, bottom: 32 });
  }

  // ════════════ 导出进度蒙层 ════════════

  @Builder
  ExportOverlay() {
    Column() {
      Blank().layoutWeight(1);

      Column({ space: 20 }) {
        // 动画圆圈（用进度条代替）
        Stack() {
          Circle()
            .width(80).height(80)
            .fill(Color.Transparent)
            .stroke(HuJiColor.SURFACE_ELEVATED)
            .strokeWidth(4);
          Circle()
            .width(80).height(80)
            .fill(Color.Transparent)
            .stroke(HuJiColor.BRAND_ACCENT)
            .strokeWidth(4)
            .strokeDashArray([Math.PI * 80 * this.exportProgress / 100, Math.PI * 80]);
          Text(`${this.exportProgress}%`)
            .fontSize(HuJiSize.FONT_TITLE_M)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY);
        }

        Text(this.exportMessage || '准备中...')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .textAlign(TextAlign.Center);

        // 进度条
        Stack({ alignContent: Alignment.Start }) {
          Column()
            .width('100%').height(4).borderRadius(2)
            .backgroundColor(HuJiColor.SURFACE_ELEVATED);
          Column()
            .width(`${this.exportProgress}%`)
            .height(4).borderRadius(2)
            .linearGradient({ angle: 90, colors: [['#B8743D', 0], ['#D4AF7A', 1]] });
        }
        .width('80%');
      }
      .width('85%')
      .padding({ top: 36, bottom: 36, left: 24, right: 24 })
      .borderRadius(HuJiSize.RADIUS_L)
      .backgroundColor(HuJiColor.SURFACE)
      .alignItems(HorizontalAlign.Center);

      Blank().layoutWeight(1);
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#B3000000')
    .justifyContent(FlexAlign.Center);
  }

  // ════════════ 导出完成弹窗 ════════════

  @Builder
  ExportDoneOverlay() {
    Column() {
      Blank().layoutWeight(1);

      Column({ space: 16 }) {
        Text('✓')
          .fontSize(48)
          .fontColor(HuJiColor.SUCCESS);

        Text('视频已生成')
          .fontSize(HuJiSize.FONT_TITLE_M)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);

        Text('已保存到系统相册')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_TERTIARY);

        // 分享视频到微信
        Row() {
          Text('↗  分享到微信')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY);
        }
        .width('80%')
        .height(44)
        .justifyContent(FlexAlign.Center)
        .borderRadius(22)
        .linearGradient({ angle: 90, colors: [['#B8743D', 0], ['#D4AF7A', 1]] })
        .margin({ top: 8 })
        .onClick(() => this.shareVideo());

        // 完成按钮
        Text('完成')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .padding({ top: 8, bottom: 8 })
          .onClick(() => {
            this.exportDone = false;
            this.lastMp4Path = '';
          });
      }
      .width('85%')
      .padding({ top: 36, bottom: 24, left: 24, right: 24 })
      .borderRadius(HuJiSize.RADIUS_L)
      .backgroundColor(HuJiColor.SURFACE)
      .alignItems(HorizontalAlign.Center);

      Blank().layoutWeight(1);
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#B3000000')
    .justifyContent(FlexAlign.Center);
  }

  // ════════════ BGM 选择弹窗 ════════════

  @Builder
  BgmPickerOverlay() {
    Column() {
      Blank().layoutWeight(1);

      Column({ space: 0 }) {
        // 标题
        Row() {
          Text('选择背景音乐')
            .fontSize(HuJiSize.FONT_TITLE_S)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY);
          Blank().layoutWeight(1);
          Text('✕')
            .fontSize(20)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .onClick(() => { this.showBgmPicker = false; });
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 20, bottom: 12 });

        // 选项列表
        ForEach(BGM_OPTIONS, (opt: BgmOption) => {
          Row() {
            Column() {
              Text(opt.label)
                .fontSize(HuJiSize.FONT_BODY_M)
                .fontColor(this.bgmKey === opt.key ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_PRIMARY);
              Text(opt.desc)
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .margin({ top: 2 });
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1);

            if (this.bgmKey === opt.key) {
              Text('✓')
                .fontSize(18)
                .fontColor(HuJiColor.BRAND_ACCENT);
            }
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 14, bottom: 14 })
          .backgroundColor(this.bgmKey === opt.key ? HuJiColor.SURFACE_ELEVATED : Color.Transparent)
          .onClick(() => {
            this.bgmKey = opt.key;
            this.showBgmPicker = false;
          });
        }, (opt: BgmOption) => opt.key);

        Row().height(20);
      }
      .width('100%')
      .borderRadius({ topLeft: 20, topRight: 20 })
      .backgroundColor(HuJiColor.SURFACE);
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#80000000')
    .onClick(() => { this.showBgmPicker = false; });
  }

  // ════════════ 播放控制 ════════════

  private startPlay(): void {
    this.playing = true;
    this.scheduleNext();
  }

  private stopPlay(): void {
    this.playing = false;
    if (this.timer >= 0) { clearTimeout(this.timer); this.timer = -1; }
  }

  private scheduleNext(): void {
    if (!this.playing) return;
    this.timer = setTimeout(() => { this.fadeNext(); }, 1500);
  }

  private fadeNext(): void {
    animateTo({ duration: 250, curve: Curve.EaseOut }, () => { this.opacityVal = 0; });
    setTimeout(() => {
      this.currentIdx = (this.currentIdx + 1) % this.records.length;
      this.scaleVal = 1.0;
      this.translateX = 0;
      this.translateY = 0;
      animateTo({ duration: 250, curve: Curve.EaseIn }, () => { this.opacityVal = 1; });
      animateTo({ duration: 1700, curve: Curve.Linear }, () => {
        const dir = this.currentIdx % 4;
        if (dir === 0) { this.scaleVal = 1.08; this.translateX = -8; }
        else if (dir === 1) { this.scaleVal = 1.06; this.translateX = 6; this.translateY = -4; }
        else if (dir === 2) { this.scaleVal = 1.10; this.translateY = 6; }
        else { this.scaleVal = 1.05; this.translateX = -6; this.translateY = -6; }
      });
      this.scheduleNext();
    }, 250);
  }

  private prev(): void {
    this.stopPlay();
    if (this.currentIdx > 0) this.currentIdx--;
  }

  private next(): void {
    this.stopPlay();
    if (this.currentIdx + 1 < this.records.length) this.currentIdx++;
  }

  // ════════════ 导出 ════════════

  private async exportFrames(): Promise<void> {
    if (!this.pot || this.records.length === 0) return;
    this.stopPlay();
    this.exporting = true;
    this.exportProgress = 0;
    this.exportMessage = '准备导出...';
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const count = await VideoExportService.exportFramesToGallery(ctx, this.pot, this.records,
        (p: ExportProgress) => {
          this.exportProgress = Math.round(p.current / p.total * 100);
          this.exportMessage = p.message;
        });
      this.exporting = false;
      promptAction.showDialog({
        title: '导出完成',
        message: `已成功保存 ${count} 张影像到系统相册`,
        buttons: [{ text: '好', color: HuJiColor.BRAND_ACCENT }]
      }).catch((_e: Error) => {});
    } catch (e) {
      this.exporting = false;
      const err = e as Error;
      promptAction.showToast({ message: '导出失败: ' + err.message });
    }
  }

  private async exportMp4(): Promise<void> {
    if (!this.pot || this.records.length === 0) return;
    this.stopPlay();
    this.exporting = true;
    this.exportProgress = 0;
    this.exportMessage = '准备帧...';

    const totalPhases = 2;
    const recordCount = this.records.length;

    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const mp4Path = await VideoExportService.exportToMp4(
        ctx, this.pot, this.records,
        (p: ExportProgress) => {
          // 根据 message 判断阶段，计算总进度
          const isEncode = p.message.indexOf('编码') >= 0;
          const phaseProgress = p.current / p.total;
          if (isEncode) {
            this.exportProgress = Math.round(50 + phaseProgress * 50);
          } else {
            this.exportProgress = Math.round(phaseProgress * 50);
          }
          this.exportMessage = p.message;
        },
        this.bgmKey
      );
      this.exporting = false;
      this.lastMp4Path = mp4Path;
      this.exportDone = true;
    } catch (e) {
      this.exporting = false;
      const err = e as Error;
      promptAction.showToast({ message: '编码失败: ' + err.message });
    }
  }

  private async openInGallery(): Promise<void> {
    if (!this.lastMp4Path) return;
    const ctx = getContext(this) as common.UIAbilityContext;
    const parts = this.lastMp4Path.split('|');
    const galleryUri = parts.length > 1 ? parts[0] : '';

    if (!galleryUri) {
      promptAction.showToast({ message: '请在系统相册中查找"壶记"视频并分享' });
      return;
    }

    // 用 sendData + 相册 URI 弹出系统分享（相册文件其他应用可读）
    try {
      const want: Want = {
        action: 'ohos.want.action.sendData',
        uri: galleryUri,
        type: 'video/mp4',
        flags: wantConstant.Flags.FLAG_AUTH_READ_URI_PERMISSION
      };
      await ctx.startAbility(want);
      return;
    } catch (_e) { /* fallthrough */ }

    // 兜底：打开相册 app 首页
    try {
      const want2: Want = {
        bundleName: 'com.huawei.photos',
        abilityName: 'com.huawei.photos.MainAbility'
      };
      await ctx.startAbility(want2);
    } catch (_e) {
      promptAction.showToast({ message: '请手动打开相册，找到视频后分享到微信' });
    }
  }

  private async shareVideo(): Promise<void> {
    if (!this.lastMp4Path) return;
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const parts = this.lastMp4Path.split('|');
      const cachePath = parts.length > 1 ? parts[1] : parts[0];
      await VideoExportService.shareGalleryVideo(ctx, cachePath);
    } catch (e) {
      // 兜底：提示用户从相册分享
      promptAction.showToast({ message: '请在相册中找到视频分享到微信' });
      this.openInGallery();
    }
  }

  private async shareToFriend(): Promise<void> {
    if (!this.pot || this.records.length === 0) return;
    this.stopPlay();
    promptAction.showActionMenu({
      title: '分享包浆延时',
      buttons: [
        { text: '分享全部照片', color: HuJiColor.BRAND_ACCENT },
        { text: '分享当前这张', color: HuJiColor.TEXT_PRIMARY }
      ]
    }).then(async (r) => {
      const ctx = getContext(this) as common.UIAbilityContext;
      try {
        if (r.index === 0) {
          await VideoExportService.shareMultipleImages(ctx, this.pot!, this.records);
        } else if (r.index === 1) {
          const current = this.records[this.currentIdx];
          if (current.imagePath) {
            await VideoExportService.shareFile(ctx,
              current.imagePath.startsWith('file://') ? current.imagePath.substring(7) : current.imagePath,
              'image/jpeg');
          }
        }
      } catch (e) {
        const err = e as Error;
        promptAction.showToast({ message: err.message });
      }
    }).catch((_e: Error) => {});
  }
}
