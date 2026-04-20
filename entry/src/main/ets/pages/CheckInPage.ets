import { router, promptAction } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { TEA_TYPES, MOOD_TAGS } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';
import { Pot } from '../model/Pot';
import { PotRecord } from '../model/Record';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { VipGuard } from '../service/VipGuard';
import { FingerprintService } from '../service/FingerprintService';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';
import { HuJiNavBar } from '../components/HuJiNavBar';

@Entry
@Component
struct CheckInPage {
  @State pot: Pot | null = null;
  @State potId: string = '';
  @State note: string = '';
  @State tea: string = '';
  @State mood: string = '';
  @State imagePath: string = '';
  @State isEditMode: boolean = false;
  @State refImagePath: string = '';       // 上次打卡照片（参考叠加）
  @State showRefOverlay: boolean = true;  // 是否显示参考图叠加
  private editingRecordId: string = '';

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    this.potId = params?.potId ?? '';
    this.pot = PotRepository.getInstance().findById(this.potId);
    // 编辑模式：传入 recordId 时加载已有记录
    const recordId = params?.recordId;
    if (recordId) {
      const existing = RecordRepository.getInstance().findById(recordId);
      if (existing) {
        this.isEditMode = true;
        this.editingRecordId = existing.id;
        this.note = existing.note;
        this.tea = existing.tea;
        this.mood = existing.mood;
        this.imagePath = existing.imagePath;
      }
    }
    // 加载上次打卡照片作为角度参考
    this.loadRefImage();
  }

  private loadRefImage(): void {
    if (!this.potId) return;
    const records = RecordRepository.getInstance().listByPot(this.potId);
    // 找最近一条有照片的记录（排除正在编辑的）
    for (const r of records) {
      if (r.imagePath && r.id !== this.editingRecordId) {
        this.refImagePath = r.imagePath;
        break;
      }
    }
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({
        title: this.isEditMode ? '编辑记录' : '今日打卡',
        showBack: true,
        rightText: '完成',
        onRight: () => this.save()
      });

      Scroll() {
        Column() {
          // 当前壶
          if (this.pot) {
            this.PotHeader();
          }

          // 拍照区
          this.PhotoArea();

          // 茶种
          this.TeaSection();

          // 心境
          this.MoodSection();

          // 笔记
          Column() {
            Text('养壶笔记')
              .fontSize(HuJiSize.FONT_TITLE_S)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });
            TextArea({
              text: this.note,
              placeholder: '记下今天与它的故事…'
            })
              .placeholderColor(HuJiColor.TEXT_TERTIARY)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .fontSize(HuJiSize.FONT_BODY_L)
              .backgroundColor(HuJiColor.SURFACE)
              .borderRadius(HuJiSize.RADIUS_M)
              .padding(HuJiSize.SPACE_M)
              .height(140)
              .onChange((v: string) => {
                this.note = v;
              });
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding({
            left: HuJiSize.SPACE_XL,
            right: HuJiSize.SPACE_XL
          });

          Row().height(120);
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

  @Builder
  PotHeader() {
    Row() {
      Column() {
        PotCoverPlaceholder({
          name: this.pot!.name,
          shape: this.pot!.shape,
          clay: this.pot!.clay,
          coverHeight: 64,
          radius: HuJiSize.RADIUS_S
        });
      }
      .width(64);

      Column() {
        Text(this.pot!.name)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(this.pot!.shape + ' · ' + this.pot!.clay)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: HuJiSize.SPACE_M })
      .layoutWeight(1);

      Text(HuJiUtils.formatDateDot(Date.now()))
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.BRAND_ACCENT);
    }
    .width('100%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL, top: HuJiSize.SPACE_L });
  }

  @Builder
  PhotoArea() {
    Column() {
      Row() {
        Text('为它拍一张今日的样子')
          .fontSize(HuJiSize.FONT_TITLE_S)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .layoutWeight(1);
        // 参考图叠加开关（有参考图时显示）
        if (this.refImagePath) {
          Text(this.showRefOverlay ? '◐ 隐藏参考' : '◑ 显示参考')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .borderRadius(12)
            .backgroundColor('#33B8743D')
            .onClick(() => {
              this.showRefOverlay = !this.showRefOverlay;
            });
        }
      }
      .width('100%')
      .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });

      Stack({ alignContent: Alignment.Center }) {
        if (this.imagePath) {
          // 已拍照：显示新照片
          Image(this.imagePath)
            .width('100%')
            .height(280)
            .borderRadius(HuJiSize.RADIUS_L)
            .objectFit(ImageFit.Cover);
          // 叠加参考图轮廓（半透明，帮助确认对齐效果）
          if (this.refImagePath && this.showRefOverlay) {
            Image(this.refImagePath)
              .width('100%')
              .height(280)
              .borderRadius(HuJiSize.RADIUS_L)
              .objectFit(ImageFit.Cover)
              .opacity(0.25);
          }
        } else if (this.refImagePath && this.showRefOverlay) {
          // 未拍照 + 有参考图：显示参考图作为引导
          Stack({ alignContent: Alignment.Center }) {
            Image(this.refImagePath)
              .width('100%')
              .height(280)
              .borderRadius(HuJiSize.RADIUS_L)
              .objectFit(ImageFit.Cover)
              .opacity(0.2);
            Column() {
              Text('◉')
                .fontSize(56)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .opacity(0.8);
              Text('点击拍照 / 选择照片')
                .fontSize(HuJiSize.FONT_BODY_M)
                .fontColor(HuJiColor.TEXT_SECONDARY)
                .margin({ top: HuJiSize.SPACE_S });
              Text('参考上次角度拍摄，对比包浆更直观')
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .margin({ top: 4 });
            }
          }
          .width('100%')
          .height(280)
          .borderRadius(HuJiSize.RADIUS_L)
          .backgroundColor(HuJiColor.SURFACE)
          .clip(true);
        } else {
          // 未拍照 + 无参考图：首次拍照引导
          Stack({ alignContent: Alignment.Center }) {
            Column()
              .width('100%')
              .height(280)
              .borderRadius(HuJiSize.RADIUS_L)
              .backgroundColor(HuJiColor.SURFACE)
              .border({ width: 1.5, color: HuJiColor.BRAND_DARK, style: BorderStyle.Dashed });
            Column() {
              Text('◉')
                .fontSize(56)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .opacity(0.7);
              Text('点击拍照 / 选择照片')
                .fontSize(HuJiSize.FONT_BODY_M)
                .fontColor(HuJiColor.TEXT_SECONDARY)
                .margin({ top: HuJiSize.SPACE_S });
              Text('首张照片将作为后续拍摄的角度参考')
                .fontSize(HuJiSize.FONT_CAPTION)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .margin({ top: 4 });
            }
          }
        }
      }
      .width('100%')
      .onClick(() => {
        this.pickImage();
      });
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL });
  }

  @Builder
  TeaSection() {
    Column() {
      Text('今日所泡')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(TEA_TYPES, (opt: string) => {
          Text(opt)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(this.tea === opt ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_SECONDARY)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(18)
            .backgroundColor(this.tea === opt ? '#33B8743D' : HuJiColor.SURFACE)
            .border({
              width: this.tea === opt ? 1 : 0,
              color: HuJiColor.BRAND_PRIMARY
            })
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.tea = this.tea === opt ? '' : opt;
            });
        }, (item: string) => 'tea-' + item);
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL });
  }

  @Builder
  MoodSection() {
    Column() {
      Text('此刻心境')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(MOOD_TAGS, (opt: string) => {
          Text(opt)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(this.mood === opt ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_SECONDARY)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(18)
            .backgroundColor(this.mood === opt ? '#33B8743D' : HuJiColor.SURFACE)
            .border({
              width: this.mood === opt ? 1 : 0,
              color: HuJiColor.BRAND_PRIMARY
            })
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.mood = this.mood === opt ? '' : opt;
            });
        }, (item: string) => 'mood-' + item);
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL });
  }

  /**
   * 真机拍照 / 选择相册图
   * 使用 PhotoViewPicker(系统级图片选择器,无需额外权限)
   * 选中后将文件复制到 App 沙箱目录,保证持久访问
   */
  private async pickImage(): Promise<void> {
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = 1;
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(opts);
      if (!result || !result.photoUris || result.photoUris.length === 0) {
        return;
      }
      const srcUri = result.photoUris[0];
      const savedPath = await this.copyToSandbox(srcUri);
      this.imagePath = savedPath;
    } catch (e) {
      const err = e as Error;
      promptAction.showToast({ message: '选择图片失败:' + (err.message || '未知错误') });
    }
  }

  /**
   * 把外部相册 URI 拷贝到 App 沙箱 files 目录,返回沙箱内文件路径
   */
  private async copyToSandbox(srcUri: string): Promise<string> {
    const ctx = getContext(this) as common.UIAbilityContext;
    const filesDir = ctx.filesDir;
    const targetDir = filesDir + '/pot_records';
    if (!fs.accessSync(targetDir)) {
      fs.mkdirSync(targetDir, true);
    }
    const ext = this.guessExt(srcUri);
    const filename = `${Date.now()}_${Math.floor(Math.random() * 1000000)}${ext}`;
    const targetPath = `${targetDir}/${filename}`;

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

  private guessExt(uri: string): string {
    const lower = uri.toLowerCase();
    if (lower.indexOf('.png') >= 0) return '.png';
    if (lower.indexOf('.webp') >= 0) return '.webp';
    if (lower.indexOf('.heic') >= 0) return '.heic';
    return '.jpg';
  }

  private async save(): Promise<void> {
    if (!this.potId || !this.pot) {
      promptAction.showToast({ message: '请先选择壶' });
      return;
    }

    if (this.isEditMode) {
      // 编辑已有记录
      const rec = new PotRecord();
      rec.id = this.editingRecordId;
      rec.potId = this.potId;
      rec.imagePath = this.imagePath;
      rec.note = this.note;
      rec.tea = this.tea;
      rec.mood = this.mood;
      const original = RecordRepository.getInstance().findById(this.editingRecordId);
      rec.createdAt = original ? original.createdAt : Date.now();
      await RecordRepository.getInstance().update(rec);
      promptAction.showToast({ message: '记录已更新' });
    } else {
      // 新增模式 → 检查会员限制
      if (!VipGuard.canAddRecord(this.potId)) {
        VipGuard.showAddRecordPaywall();
        return;
      }
      const rec = new PotRecord();
      rec.potId = this.potId;
      rec.imagePath = this.imagePath;
      rec.note = this.note;
      rec.tea = this.tea;
      rec.mood = this.mood;
      rec.createdAt = Date.now();
      await RecordRepository.getInstance().add(rec);
      promptAction.showToast({ message: '今日打卡成功' });
    }

    // 联动更新壶封面
    // 仅当壶当前没有封面时，才把最早一条打卡照片自动设为封面
    if (this.pot) {
      this.pot.updatedAt = Date.now();
      if (!this.pot.coverPath) {
        const records = RecordRepository.getInstance().listByPot(this.potId);
        const earliest = records
          .filter(r => r.imagePath)
          .sort((a, b) => a.createdAt - b.createdAt)[0];
        if (earliest) {
          this.pot.coverPath = earliest.imagePath;
          // 同时提取指纹
          try {
            this.pot.fingerprint = await FingerprintService.getInstance().extractHash(earliest.imagePath);
          } catch (_) {}
        }
      }
      await PotRepository.getInstance().update(this.pot);
    }

    // 触发首页/壶柜/我的页刷新
    const key = (AppStorage.get<number>('globalRefreshKey') ?? 0) + 1;
    AppStorage.set('globalRefreshKey', key);

    router.back();
  }
}
