import { router, promptAction } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst, POT_SHAPES, POT_CLAYS } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';
import { PotNumbering } from '../common/PotNumbering';
import { Pot } from '../model/Pot';
import { PotPhoto } from '../model/PotPhoto';
import { PotRepository } from '../service/PotRepository';
import { VipGuard } from '../service/VipGuard';
import { FingerprintService } from '../service/FingerprintService';
import { EmbeddingService } from '../service/EmbeddingService';
import { PotEmbedding } from '../model/Pot';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';
import { PotPhotoGrid } from '../components/PotPhotoGrid';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { HuJiButton, HuJiButtonType } from '../components/HuJiButton';

@Entry
@Component
struct AddPotPage {
  @State isEditMode: boolean = false;
  @State showShapePicker: boolean = false;
  @State showClayPicker: boolean = false;
  // 所有表单字段用独立 @State，彻底避免 @Builder 回调 this 丢失
  @State potName: string = '';
  @State selectedShape: string = '';
  @State selectedClay: string = '';
  @State author: string = '';
  @State capacityMl: string = '';
  @State purchasePrice: string = '';
  @State source: string = '';
  @State note: string = '';
  @State coverPath: string = '';   // 当前封面
  @State photos: PotPhoto[] = [];  // 多角度照片
  // 保存中进度遮罩状态
  @State saving: boolean = false;
  @State savingStage: string = '';
  private editingId: string = '';
  private createdAt: number = 0;
  private existingRegNumber: string = '';
  private existingRegCode: string = '';

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;

    const potId = params?.potId;
    if (potId) {
      const exist = PotRepository.getInstance().findById(potId);
      if (exist) {
        this.isEditMode = true;
        this.editingId = exist.id;
        this.createdAt = exist.createdAt;
        this.potName = exist.name;
        this.selectedShape = exist.shape;
        this.selectedClay = exist.clay;
        this.author = exist.author;
        this.capacityMl = exist.capacityMl > 0 ? exist.capacityMl.toString() : '';
        this.purchasePrice = exist.purchasePrice > 0 ? exist.purchasePrice.toString() : '';
        this.source = exist.source;
        this.note = exist.note;
        this.coverPath = exist.coverPath;
        this.photos = exist.photos.slice();
        this.existingRegNumber = exist.registrationNumber;
        this.existingRegCode = exist.registryCode;
        // 规范化 isCover 标记:如果老数据的 coverPath 对应某张照片,把它标记为 isCover
        // 如果 coverPath 不对应任何照片(文件丢失/换过),fallback 走 syncCoverPath 重算
        if (this.photos.length > 0) {
          const coverPhoto = this.photos.find(p => p.path === this.coverPath);
          if (coverPhoto) {
            this.photos = this.photos.map(p => {
              const np = PotPhoto.assign(p);
              np.isCover = p.path === this.coverPath;
              return np;
            });
          } else {
            // coverPath 对不上,重算
            this.syncCoverPath();
          }
        }
      }
    } else {
      // 新增模式：AI 识壶结果自动填充
      if (params?.aiShape) this.selectedShape = params.aiShape;
      if (params?.aiClay) this.selectedClay = params.aiClay;
      if (params?.aiCapacity) this.capacityMl = params.aiCapacity;
      if (params?.aiNote) this.note = params.aiNote;
      if (params?.aiCover) {
        this.coverPath = params.aiCover;
        // AI 识图传入的照片作为"正面"角度
        const photo = PotPhoto.create(params.aiCover, 'front');
        photo.label = 'AI 识壶照片';
        photo.isCover = true;
        this.photos = [photo];
      }
    }
  }

  /** 从引导拍摄页返回时，接收底款照片 */
  onPageShow(): void {
    const sealResult = AppStorage.get<string>('sealCaptureResult');
    if (sealResult) {
      AppStorage.setOrCreate<string>('sealCaptureResult', '');
      this.handleSealCaptureResult(sealResult);
    }
  }

  private async handleSealCaptureResult(srcUri: string): Promise<void> {
    try {
      const savedPath = await this.copyToSandbox(srcUri);
      const hash = await FingerprintService.getInstance().extractHash(savedPath);

      const idx = this.photos.findIndex(p => p.angle === 'seal');
      const isFirst = this.photos.length === 0;
      if (idx >= 0) {
        const old = this.photos[idx];
        const np = PotPhoto.create(savedPath, 'seal');
        np.fingerprint = hash;
        np.isCover = old.isCover;
        const newList = this.photos.slice();
        newList[idx] = np;
        this.photos = newList;
      } else {
        const np = PotPhoto.create(savedPath, 'seal');
        np.fingerprint = hash;
        np.isCover = isFirst;
        this.photos = this.photos.concat(np);
      }
      this.syncCoverPath();
    } catch (e) {
      promptAction.showToast({ message: '底款照片保存失败' });
    }
  }

  /** 点击照片槽位：底款走引导拍摄，其他走相册选图 */
  private async pickAnglePhoto(angleKey: string): Promise<void> {
    if (angleKey === 'seal') {
      // 底款特写 → 跳转引导拍摄页
      AppStorage.setOrCreate<string>('sealCaptureResult', '');
      router.pushUrl({ url: 'pages/SealCapturePage' });
      return;
    }
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = 1;
      const result = await picker.select(opts);
      if (!result || !result.photoUris || result.photoUris.length === 0) return;

      const srcUri = result.photoUris[0];
      const savedPath = await this.copyToSandbox(srcUri);

      // 提取该照片的指纹
      const hash = await FingerprintService.getInstance().extractHash(savedPath);

      // 查找是否已有该角度的照片（替换）
      const idx = this.photos.findIndex(p => p.angle === angleKey);
      const isFirst = this.photos.length === 0;
      if (idx >= 0) {
        const old = this.photos[idx];
        const np = PotPhoto.create(savedPath, angleKey);
        np.fingerprint = hash;
        np.isCover = old.isCover;
        const newList = this.photos.slice();
        newList[idx] = np;
        this.photos = newList;
      } else {
        const np = PotPhoto.create(savedPath, angleKey);
        np.fingerprint = hash;
        np.isCover = isFirst;  // 第一张自动设为封面
        this.photos = this.photos.concat(np);
      }

      // 封面同步：正面照片 或 第一张 → coverPath
      this.syncCoverPath();
    } catch (e) {
      promptAction.showToast({ message: '选择图片失败' });
    }
  }

  private async deleteAnglePhoto(angleKey: string): Promise<void> {
    this.photos = this.photos.filter(p => p.angle !== angleKey);
    this.syncCoverPath();
  }

  /**
   * 确保 coverPath 指向最佳封面
   * 优先级:手动 isCover → front → side → top → detail → seal → other → 第一张
   * 这样保证:用户手动指定的永远优先,没手动时按"正面最直观"的默认顺序
   */
  private syncCoverPath(): void {
    if (this.photos.length === 0) {
      this.coverPath = '';
      return;
    }
    // 1. 已有手动 isCover 标记 → 直接用
    const manual = this.photos.find(p => p.isCover);
    if (manual) {
      this.coverPath = manual.path;
      return;
    }
    // 2. 按角度优先级挑默认封面
    const order = ['front', 'side', 'top', 'detail', 'seal', 'other'];
    let chosen: PotPhoto | undefined;
    for (const angleKey of order) {
      chosen = this.photos.find(p => p.angle === angleKey);
      if (chosen) break;
    }
    // 3. 极端兜底:第一张
    if (!chosen) chosen = this.photos[0];
    this.coverPath = chosen.path;
    // 把选中的标记为 isCover
    const chosenPath = chosen.path;
    this.photos = this.photos.map(p => {
      const np = PotPhoto.assign(p);
      np.isCover = p.path === chosenPath;
      return np;
    });
  }

  /** 手动把某个角度的照片设为封面 */
  private async setAsCover(angleKey: string): Promise<void> {
    const target = this.photos.find(p => p.angle === angleKey);
    if (!target) return;
    this.coverPath = target.path;
    const targetPath = target.path;
    this.photos = this.photos.map(p => {
      const np = PotPhoto.assign(p);
      np.isCover = p.path === targetPath;
      return np;
    });
    promptAction.showToast({ message: '已设为封面' });
  }

  private async copyToSandbox(srcUri: string): Promise<string> {
    const ctx = getContext(this) as common.UIAbilityContext;
    const filesDir = ctx.filesDir;
    const targetDir = filesDir + '/pot_photos';
    if (!fs.accessSync(targetDir)) {
      fs.mkdirSync(targetDir, true);
    }
    const filename = `${Date.now()}_${Math.floor(Math.random() * 1000000)}.jpg`;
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

  private onShapePicked(v: string): void {
    this.selectedShape = v;
    this.showShapePicker = false;
  }

  private onClayPicked(v: string): void {
    this.selectedClay = v;
    this.showClayPicker = false;
  }

  build() {
    Stack() {
      // 主内容
      Column() {
        Row().height(44);
        HuJiNavBar({
          title: this.isEditMode ? '编辑壶' : '新藏一壶',
          showBack: true,
          rightText: '保存',
          onRight: () => this.save()
        });

        Scroll() {
          Column() {
            // 封面预览
            Column() {
              PotCoverPlaceholder({
                name: this.potName || '壶',
                shape: this.selectedShape,
                clay: this.selectedClay,
                coverPath: this.coverPath,
                coverHeight: 200,
                radius: HuJiSize.RADIUS_L
              });
              if (!this.coverPath) {
                Text('封面将由正面照片自动生成')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ top: 8 });
              }
            }
            .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL, top: HuJiSize.SPACE_L });

            // 多角度照片网格
            Column() {
              PotPhotoGrid({
                photos: $photos,
                onPickPhoto: (angle: string) => { this.pickAnglePhoto(angle); },
                onDeletePhoto: (angle: string) => { this.deleteAnglePhoto(angle); },
                onSetCover: (angle: string) => { this.setAsCover(angle); },
              });
            }
            .width('100%')
            .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL, top: HuJiSize.SPACE_L });

            // 表单 — 全部内联，不使用 @Builder 传回调
            Column() {
              // 壶名
              Column() {
                Text('壶名')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ bottom: 6 });
                TextInput({ text: this.potName, placeholder: '为它取个名字' })
                  .placeholderColor(HuJiColor.TEXT_TERTIARY)
                  .fontColor(HuJiColor.TEXT_PRIMARY)
                  .fontSize(HuJiSize.FONT_BODY_L)
                  .backgroundColor(HuJiColor.SURFACE)
                  .borderRadius(HuJiSize.RADIUS_M)
                  .padding(HuJiSize.SPACE_M)
                  .height(48)
                  .onChange((v: string) => { this.potName = v; });
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ bottom: HuJiSize.SPACE_M });

              // 器型
              Column() {
                Text('器型')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ bottom: 6 });
                Row() {
                  Text(this.selectedShape || '请选择')
                    .fontSize(HuJiSize.FONT_BODY_L)
                    .fontColor(this.selectedShape ? HuJiColor.TEXT_PRIMARY : HuJiColor.TEXT_TERTIARY)
                    .layoutWeight(1);
                  Text('›')
                    .fontSize(20)
                    .fontColor(HuJiColor.TEXT_TERTIARY);
                }
                .width('100%')
                .height(48)
                .padding(HuJiSize.SPACE_M)
                .backgroundColor(HuJiColor.SURFACE)
                .borderRadius(HuJiSize.RADIUS_M)
                .onClick(() => { this.showShapePicker = true; });
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ bottom: HuJiSize.SPACE_M });

              // 泥料
              Column() {
                Text('泥料')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ bottom: 6 });
                Row() {
                  Text(this.selectedClay || '请选择')
                    .fontSize(HuJiSize.FONT_BODY_L)
                    .fontColor(this.selectedClay ? HuJiColor.TEXT_PRIMARY : HuJiColor.TEXT_TERTIARY)
                    .layoutWeight(1);
                  Text('›')
                    .fontSize(20)
                    .fontColor(HuJiColor.TEXT_TERTIARY);
                }
                .width('100%')
                .height(48)
                .padding(HuJiSize.SPACE_M)
                .backgroundColor(HuJiColor.SURFACE)
                .borderRadius(HuJiSize.RADIUS_M)
                .onClick(() => { this.showClayPicker = true; });
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ bottom: HuJiSize.SPACE_M });

              // 作者
              Column() {
                Text('作者')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ bottom: 6 });
                TextInput({ text: this.author, placeholder: '工艺师姓名(可空)' })
                  .placeholderColor(HuJiColor.TEXT_TERTIARY)
                  .fontColor(HuJiColor.TEXT_PRIMARY)
                  .fontSize(HuJiSize.FONT_BODY_L)
                  .backgroundColor(HuJiColor.SURFACE)
                  .borderRadius(HuJiSize.RADIUS_M)
                  .padding(HuJiSize.SPACE_M)
                  .height(48)
                  .onChange((v: string) => { this.author = v; });
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ bottom: HuJiSize.SPACE_M });

              // 容量
              Column() {
                Text('容量(ml)')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ bottom: 6 });
                TextInput({ text: this.capacityMl, placeholder: '如 200' })
                  .placeholderColor(HuJiColor.TEXT_TERTIARY)
                  .fontColor(HuJiColor.TEXT_PRIMARY)
                  .fontSize(HuJiSize.FONT_BODY_L)
                  .backgroundColor(HuJiColor.SURFACE)
                  .borderRadius(HuJiSize.RADIUS_M)
                  .padding(HuJiSize.SPACE_M)
                  .height(48)
                  .type(InputType.Number)
                  .onChange((v: string) => { this.capacityMl = v; });
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ bottom: HuJiSize.SPACE_M });

              // 购入价格
              Column() {
                Text('购入价格(¥)')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ bottom: 6 });
                TextInput({ text: this.purchasePrice, placeholder: '可空' })
                  .placeholderColor(HuJiColor.TEXT_TERTIARY)
                  .fontColor(HuJiColor.TEXT_PRIMARY)
                  .fontSize(HuJiSize.FONT_BODY_L)
                  .backgroundColor(HuJiColor.SURFACE)
                  .borderRadius(HuJiSize.RADIUS_M)
                  .padding(HuJiSize.SPACE_M)
                  .height(48)
                  .type(InputType.Number)
                  .onChange((v: string) => { this.purchasePrice = v; });
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ bottom: HuJiSize.SPACE_M });

              // 购入来源
              Column() {
                Text('购入来源')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ bottom: 6 });
                TextInput({ text: this.source, placeholder: '如 宜兴丁蜀镇' })
                  .placeholderColor(HuJiColor.TEXT_TERTIARY)
                  .fontColor(HuJiColor.TEXT_PRIMARY)
                  .fontSize(HuJiSize.FONT_BODY_L)
                  .backgroundColor(HuJiColor.SURFACE)
                  .borderRadius(HuJiSize.RADIUS_M)
                  .padding(HuJiSize.SPACE_M)
                  .height(48)
                  .onChange((v: string) => { this.source = v; });
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ bottom: HuJiSize.SPACE_M });

              // 备注
              Column() {
                Text('备注')
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY)
                  .margin({ bottom: 6 });
                TextInput({ text: this.note, placeholder: '关于这把壶的故事' })
                  .placeholderColor(HuJiColor.TEXT_TERTIARY)
                  .fontColor(HuJiColor.TEXT_PRIMARY)
                  .fontSize(HuJiSize.FONT_BODY_L)
                  .backgroundColor(HuJiColor.SURFACE)
                  .borderRadius(HuJiSize.RADIUS_M)
                  .padding(HuJiSize.SPACE_M)
                  .height(48)
                  .onChange((v: string) => { this.note = v; });
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ bottom: HuJiSize.SPACE_M });
            }
            .padding(HuJiSize.SPACE_XL);

            Row().height(80);
          }
          .width('100%');
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off);
      }
      .width('100%')
      .height('100%');

      // 器型选择浮层
      if (this.showShapePicker) {
        Column() {
          Column()
            .width('100%')
            .layoutWeight(1)
            .backgroundColor('#80000000')
            .onClick(() => { this.showShapePicker = false; });

          Column() {
            Row() {
              Text('选择器型')
                .fontSize(HuJiSize.FONT_TITLE_S)
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .fontColor(HuJiColor.TEXT_PRIMARY)
                .layoutWeight(1);
              Text('×')
                .fontSize(24)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .onClick(() => { this.showShapePicker = false; });
            }
            .width('100%')
            .padding(HuJiSize.SPACE_L);

            Scroll() {
              Column() {
                ForEach(POT_SHAPES, (opt: string) => {
                  Row() {
                    Text(opt)
                      .fontSize(HuJiSize.FONT_BODY_L)
                      .fontColor(HuJiColor.TEXT_PRIMARY)
                      .layoutWeight(1);
                    if (opt === this.selectedShape) {
                      Text('✓')
                        .fontSize(HuJiSize.FONT_BODY_L)
                        .fontColor(HuJiColor.BRAND_ACCENT);
                    }
                  }
                  .width('100%')
                  .height(52)
                  .padding({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L })
                  .border({ width: { bottom: 0.5 }, color: HuJiColor.DIVIDER })
                  .onClick(() => this.onShapePicked(opt));
                }, (item: string) => item);
              }
            }
            .height(360)
            .scrollBar(BarState.Off);
          }
          .width('100%')
          .backgroundColor(HuJiColor.BG_SECONDARY)
          .borderRadius({ topLeft: HuJiSize.RADIUS_XL, topRight: HuJiSize.RADIUS_XL })
          .padding({ bottom: 32 });
        }
        .width('100%')
        .height('100%');
      }

      // 泥料选择浮层
      if (this.showClayPicker) {
        Column() {
          Column()
            .width('100%')
            .layoutWeight(1)
            .backgroundColor('#80000000')
            .onClick(() => { this.showClayPicker = false; });

          Column() {
            Row() {
              Text('选择泥料')
                .fontSize(HuJiSize.FONT_TITLE_S)
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .fontColor(HuJiColor.TEXT_PRIMARY)
                .layoutWeight(1);
              Text('×')
                .fontSize(24)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .onClick(() => { this.showClayPicker = false; });
            }
            .width('100%')
            .padding(HuJiSize.SPACE_L);

            Scroll() {
              Column() {
                ForEach(POT_CLAYS, (opt: string) => {
                  Row() {
                    Text(opt)
                      .fontSize(HuJiSize.FONT_BODY_L)
                      .fontColor(HuJiColor.TEXT_PRIMARY)
                      .layoutWeight(1);
                    if (opt === this.selectedClay) {
                      Text('✓')
                        .fontSize(HuJiSize.FONT_BODY_L)
                        .fontColor(HuJiColor.BRAND_ACCENT);
                    }
                  }
                  .width('100%')
                  .height(52)
                  .padding({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L })
                  .border({ width: { bottom: 0.5 }, color: HuJiColor.DIVIDER })
                  .onClick(() => this.onClayPicked(opt));
                }, (item: string) => item);
              }
            }
            .height(360)
            .scrollBar(BarState.Off);
          }
          .width('100%')
          .backgroundColor(HuJiColor.BG_SECONDARY)
          .borderRadius({ topLeft: HuJiSize.RADIUS_XL, topRight: HuJiSize.RADIUS_XL })
          .padding({ bottom: 32 });
        }
        .width('100%')
        .height('100%');
      }

      // ===== 保存进度遮罩 =====
      if (this.saving) {
        this.SaveOverlay();
      }
    }
    .width('100%')
    .height('100%');
  }

  @Builder
  SaveOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      // 遮罩
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#CC000000');

      // 保存卡
      Column() {
        LoadingProgress()
          .width(48)
          .height(48)
          .color(HuJiColor.BRAND_ACCENT);

        Text(this.savingStage || '保存中…')
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .margin({ top: HuJiSize.SPACE_M });

        Text('DINOv2 特征提取约 5 秒\n请勿关闭页面')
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
    .hitTestBehavior(HitTestMode.Block);
  }

  private async save(): Promise<void> {
    if (!this.potName.trim()) {
      promptAction.showToast({ message: '壶名不能为空' });
      return;
    }
    // 新增模式 → 检查会员限制
    if (!this.isEditMode && !VipGuard.canAddPot()) {
      VipGuard.showAddPotPaywall();
      return;
    }

    // 开启保存进度遮罩
    this.saving = true;
    this.savingStage = '准备中…';
    await new Promise<void>(resolve => setTimeout(resolve, 16));

    // 从独立 @State 变量组装 Pot 对象
    const pot = new Pot();
    pot.id = this.editingId;
    pot.name = this.potName.trim();
    pot.shape = this.selectedShape;
    pot.clay = this.selectedClay;
    pot.author = this.author;
    pot.capacityMl = parseInt(this.capacityMl) || 0;
    pot.purchasePrice = parseInt(this.purchasePrice) || 0;
    pot.source = this.source;
    pot.note = this.note;
    pot.coverPath = this.coverPath;
    pot.photos = this.photos.slice();
    pot.createdAt = this.createdAt || Date.now();
    pot.updatedAt = Date.now();

    // === 主指纹 ===
    this.savingStage = '计算粗筛特征…';
    await new Promise<void>(resolve => setTimeout(resolve, 0));
    // 优先从底款照片生成，其次从其他照片
    const fp = FingerprintService.getInstance();
    const sealPhoto = this.photos.find(p => p.angle === 'seal');
    if (sealPhoto && sealPhoto.fingerprint) {
      pot.primaryFingerprint = sealPhoto.fingerprint;
    } else if (this.photos.length > 0 && this.photos[0].fingerprint) {
      pot.primaryFingerprint = this.photos[0].fingerprint;
    } else if (this.coverPath) {
      try {
        pot.primaryFingerprint = await fp.extractHash(this.coverPath);
      } catch (_) {}
    }
    pot.fingerprint = pot.primaryFingerprint;  // 保持兼容

    // === 深度嵌入向量 — 纯底款识别架构 ===
    // 识别时只拍底款,底款近距离拍摄背景占比 < 30%,不需要前置分割
    try {
      const embedSvc = EmbeddingService.getInstance();
      if (embedSvc.isAvailable()) {
        const newEmbs: PotEmbedding[] = [];
        for (const photo of pot.photos) {
          if (photo.angle !== 'seal') continue;
          if (!photo.path) continue;
          this.savingStage = '提取底款深度特征…';
          await new Promise<void>(resolve => setTimeout(resolve, 0));
          const vec = await embedSvc.extract(photo.path);
          if (vec && vec.length > 0) {
            newEmbs.push(PotEmbedding.create(photo.angle, vec));
          }
        }
        pot.embeddings = newEmbs;
      }
    } catch (_) {}

    // === 双编号 ===
    if (this.isEditMode) {
      pot.registrationNumber = this.existingRegNumber;
      pot.registryCode = this.existingRegCode;
      // 如果老壶没有编号，补生成
      if (!pot.registrationNumber) {
        pot.registrationNumber = PotNumbering.genRegistrationNumber(PotRepository.getInstance().list());
      }
      if (!pot.registryCode && pot.primaryFingerprint) {
        pot.registryCode = PotNumbering.genRegistryCode(pot.primaryFingerprint);
      }
    } else {
      pot.registrationNumber = PotNumbering.genRegistrationNumber(PotRepository.getInstance().list());
      if (pot.primaryFingerprint) {
        pot.registryCode = PotNumbering.genRegistryCode(pot.primaryFingerprint);
      }
    }

    this.savingStage = '写入数据库…';
    await new Promise<void>(resolve => setTimeout(resolve, 0));

    if (this.isEditMode) {
      await PotRepository.getInstance().update(pot);
      promptAction.showToast({ message: '已更新' });
    } else {
      await PotRepository.getInstance().add(pot);
      promptAction.showToast({ message: '已添加,愿你与它结深缘' });
    }

    // 触发首页/壶柜刷新 — 用 setOrCreate 强制创建/更新,确保所有订阅者 @Watch 都被触发
    const key = (AppStorage.get<number>('globalRefreshKey') ?? 0) + 1;
    AppStorage.setOrCreate('globalRefreshKey', key);

    // 完成状态短暂停留
    this.savingStage = '完成';
    await new Promise<void>(resolve => setTimeout(resolve, 300));
    this.saving = false;
    this.savingStage = '';

    router.back();
  }
}
