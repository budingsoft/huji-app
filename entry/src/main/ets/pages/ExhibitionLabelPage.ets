import { router, promptAction, componentSnapshot } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common, abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { VideoExportService } from '../service/VideoExportService';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiUtils } from '../common/Utils';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { PotCoverPlaceholder } from '../components/PotCoverPlaceholder';
import { Pot } from '../model/Pot';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';

/**
 * 展签长图 — 壶记 · 私人珍藏展
 *
 * 海报型构图:品牌头 → 主图 → 壶名 → 信息栏 → 铭文引句 → 统计 → 编号/二维码 → 落款
 * 截图后保存到相册或分享,作为社交分享主物料
 */
@Entry
@Component
struct ExhibitionLabelPage {
  @State pot: Pot | null = null;
  @State records: number = 0;
  @State daysOwned: number = 0;
  @State polishScore: string = '0';
  @State regNumber: string = '';
  @State registryCode: string = '';
  @State fingerprint: string = '';
  @State qrContent: string = '';

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    const potId = params?.potId;
    if (potId) {
      this.pot = PotRepository.getInstance().findById(potId);
      if (this.pot) {
        this.records = RecordRepository.getInstance().countByPot(potId);
        this.daysOwned = HuJiUtils.daysBetween(this.pot.createdAt, Date.now()) + 1;
        this.regNumber = this.pot.registrationNumber;
        this.fingerprint = this.pot.primaryFingerprint || this.pot.fingerprint;
        this.registryCode = this.pot.registryCode;
        this.polishScore = this.computePolish();
        this.qrContent = this.buildQrContent();
      }
    }
  }

  private computePolish(): string {
    const a = Math.min(this.records * 2, 60);
    const b = Math.min(this.daysOwned, 40);
    return Math.min(a + b, 100).toString();
  }

  private buildQrContent(): string {
    if (!this.pot) return '';
    const params: string[] = [];
    if (this.regNumber) params.push(`reg=${encodeURIComponent(this.regNumber)}`);
    if (this.registryCode) params.push(`code=${encodeURIComponent(this.registryCode)}`);
    if (this.fingerprint) params.push(`fp=${this.fingerprint.toLowerCase()}`);
    if (this.pot.name) params.push(`n=${encodeURIComponent(this.pot.name)}`);
    return `huji://pot/open?${params.join('&')}`;
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '私人珍藏展' });

      if (!this.pot) {
        Column() {
          Text('未选择壶')
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontColor(HuJiColor.TEXT_TERTIARY);
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center);
      } else {
        Scroll() {
          Column() {
            Row().height(HuJiSize.SPACE_L);
            this.ExhibitionPoster();
            Row().height(HuJiSize.SPACE_XL);

            Row() {
              this.ActionButton('保存到相册', '⬇', () => this.saveToGallery());
              Blank().width(12);
              this.ActionButton('分享', '→', () => this.share());
            }
            .width('92%')
            .alignSelf(ItemAlign.Center);

            Row().height(HuJiSize.SPACE_L);
            Text('长按壶名可复制 · 截图保存后可一键分享至朋友圈')
              .fontSize(10)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .opacity(0.6);

            Row().height(80);
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center);
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off);
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }

  @Builder
  ExhibitionPoster() {
    Column() {
      // ===== 品牌头 =====
      Column() {
        Row()
          .width('30%')
          .height(0.5)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.6);
        Row() {
          Text('◆')
            .fontSize(8)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.7)
            .margin({ right: 10 });
          Text('壶 记')
            .fontSize(14)
            .letterSpacing(6)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .fontWeight(HuJiFont.WEIGHT_BOLD);
          Text('◆')
            .fontSize(8)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.7)
            .margin({ left: 10 });
        }
        .margin({ top: 10, bottom: 6 });
        Text('私人珍藏展 · Private Collection')
          .fontSize(9)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .letterSpacing(3)
          .opacity(0.7);
        Row()
          .width('30%')
          .height(0.5)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.6)
          .margin({ top: 10 });
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: HuJiSize.SPACE_XXL, bottom: HuJiSize.SPACE_L });

      // ===== 主展品图 =====
      Column() {
        PotCoverPlaceholder({
          name: this.pot!.name,
          shape: this.pot!.shape,
          clay: this.pot!.clay,
          coverPath: this.pot!.coverPath,
          coverHeight: 340,
          contain: true,
          radius: HuJiSize.RADIUS_M,
          showLabel: true
        });
      }
      .width('86%')
      .padding(2)
      .backgroundColor('#0F0B08')
      .border({ width: 0.5, color: HuJiColor.BRAND_ACCENT })
      .borderRadius(HuJiSize.RADIUS_M)
      .margin({ bottom: HuJiSize.SPACE_L });

      // ===== 壶名区 =====
      Column() {
        Text(this.pot!.name)
          .fontSize(36)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .letterSpacing(4)
          .textAlign(TextAlign.Center);

        Row() {
          Row()
            .width(20)
            .height(0.5)
            .backgroundColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.6)
            .margin({ right: 10 });
          Text(`${this.pot!.shape || ''} · ${this.pot!.clay || ''}`)
            .fontSize(12)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .letterSpacing(2);
          Row()
            .width(20)
            .height(0.5)
            .backgroundColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.6)
            .margin({ left: 10 });
        }
        .margin({ top: 10 });

        if (this.pot!.author) {
          Text(`【${this.pot!.author} 制】`)
            .fontSize(11)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .opacity(0.8)
            .letterSpacing(1)
            .margin({ top: 6 });
        }
      }
      .width('100%')
      .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_L });

      // ===== 双烫金线 =====
      Column() {
        Row()
          .width('70%')
          .height(0.5)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.7);
        Row()
          .width('70%')
          .height(0.5)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.4)
          .margin({ top: 2 });
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .margin({ bottom: HuJiSize.SPACE_L });

      // ===== 信息栏 =====
      Column() {
        this.InfoLine('容        量', this.pot!.capacityMl > 0 ? `${this.pot!.capacityMl} ml` : '—');
        this.InfoLine('入藏日期', HuJiUtils.formatDateDot(this.pot!.createdAt));
        if (this.pot!.purchaseDate > 0) {
          this.InfoLine('购入日期', HuJiUtils.formatDateDot(this.pot!.purchaseDate));
        }
        this.InfoLine('相伴时光', `${this.daysOwned} 日`);
        this.InfoLine('累计养护', `${this.records} 次`);
      }
      .width('78%')
      .padding({ top: HuJiSize.SPACE_S, bottom: HuJiSize.SPACE_M });

      // ===== 铭文引句 =====
      if (this.pot!.note) {
        Column() {
          Row()
            .width(40)
            .height(0.5)
            .backgroundColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.5)
            .margin({ bottom: 10 });
          Text('"')
            .fontSize(32)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.5)
            .lineHeight(20);
          Text(this.pot!.note)
            .fontSize(13)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .lineHeight(22)
            .letterSpacing(1)
            .textAlign(TextAlign.Center)
            .margin({ top: 6, bottom: 4 });
          Text('"')
            .fontSize(32)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.5)
            .lineHeight(20);
          Row()
            .width(40)
            .height(0.5)
            .backgroundColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.5)
            .margin({ top: 10 });
        }
        .width('78%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });
      }

      // ===== 统计三连 =====
      Row() {
        this.StatCell(this.daysOwned.toString(), '日', '相伴时光');
        Column()
          .width(0.5)
          .height(40)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.3);
        this.StatCell(this.records.toString(), '次', '养护记录');
        Column()
          .width(0.5)
          .height(40)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.3);
        this.StatCell(this.polishScore, '°', '包浆评分');
      }
      .width('86%')
      .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_L })
      .justifyContent(FlexAlign.SpaceAround);

      // ===== 防伪签名区 =====
      Column() {
        Row()
          .width('50%')
          .height(0.5)
          .backgroundColor(HuJiColor.DIVIDER)
          .margin({ bottom: HuJiSize.SPACE_M });

        Row() {
          // 左:入库编号 + 壶籍码
          Column() {
            Text('入库编号')
              .fontSize(9)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .letterSpacing(1);
            Text(this.regNumber || '—')
              .fontSize(11)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .letterSpacing(1)
              .margin({ top: 4 });
            Text('壶籍印章')
              .fontSize(9)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .letterSpacing(1)
              .margin({ top: 10 });
            Text(this.registryCode ? `HJ·${this.registryCode}` : '—')
              .fontSize(11)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .letterSpacing(1)
              .margin({ top: 4 });
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1);

          // 右:二维码
          if (this.qrContent) {
            Column() {
              Column() {
                QRCode(this.qrContent)
                  .color('#1A0E08')
                  .backgroundColor('#F5E9D3')
                  .width(80)
                  .height(80);
              }
              .padding(6)
              .backgroundColor('#F5E9D3')
              .borderRadius(4)
              .border({ width: 0.5, color: HuJiColor.BRAND_ACCENT });
              Text('扫码查验')
                .fontSize(8)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .letterSpacing(1)
                .margin({ top: 4 });
            }
            .alignItems(HorizontalAlign.Center);
          }
        }
        .width('78%');
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: HuJiSize.SPACE_S });

      // ===== 落款 =====
      Column() {
        Row()
          .width('30%')
          .height(0.5)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.4)
          .margin({ bottom: 10 });
        Text('壶 记')
          .fontSize(11)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .letterSpacing(4)
          .opacity(0.85);
        Text(`签发于 ${HuJiUtils.formatDateDot(Date.now())}`)
          .fontSize(9)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .opacity(0.6)
          .letterSpacing(1)
          .margin({ top: 4 });
        Text('HUJI · PRIVATE COLLECTION')
          .fontSize(7)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .opacity(0.4)
          .letterSpacing(2)
          .margin({ top: 4 });
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_XXL });
    }
    .width('92%')
    .backgroundColor(HuJiColor.BG_SECONDARY)
    .borderRadius(HuJiSize.RADIUS_L)
    .clip(true)
    .border({ width: 1, color: HuJiColor.BRAND_DARK })
    .alignSelf(ItemAlign.Center)
    .linearGradient({
      angle: 160,
      colors: [['#1A130D', 0], ['#221912', 0.5], ['#0F0B08', 1]]
    })
    .id('exhibitionLabel');
  }

  @Builder
  InfoLine(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .letterSpacing(1)
        .width(72);
      Text(':')
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_TERTIARY);
      Text(value)
        .fontSize(12)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1)
        .margin({ left: HuJiSize.SPACE_M });
    }
    .width('100%')
    .padding({ top: 5, bottom: 5 });
  }

  @Builder
  StatCell(value: string, unit: string, label: string) {
    Column() {
      Row() {
        Text(value)
          .fontSize(22)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.BRAND_ACCENT);
        Text(unit)
          .fontSize(10)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .opacity(0.7)
          .margin({ left: 2, bottom: 2 });
      }
      .alignItems(VerticalAlign.Bottom);
      Text(label)
        .fontSize(9)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .letterSpacing(1)
        .margin({ top: 2 });
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center);
  }

  @Builder
  ActionButton(label: string, icon: string, onTap: () => void) {
    Row() {
      Text(icon)
        .fontSize(16)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ right: 6 });
      Text(label)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD);
    }
    .layoutWeight(1)
    .height(48)
    .justifyContent(FlexAlign.Center)
    .borderRadius(HuJiSize.RADIUS_M)
    .backgroundColor(HuJiColor.BRAND_PRIMARY)
    .onClick(() => onTap());
  }

  private async capturePoster(): Promise<string> {
    const pixelMap: image.PixelMap = await componentSnapshot.get('exhibitionLabel');
    const ctx = getContext(this) as common.UIAbilityContext;
    const tempPath = `${ctx.tempDir}/exhibition_${Date.now()}.png`;
    const packer = image.createImagePacker();
    const packOpts: image.PackingOption = { format: 'image/png', quality: 100 };
    const arrayBuffer = await packer.packing(pixelMap, packOpts);
    const file = fs.openSync(tempPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
    fs.writeSync(file.fd, arrayBuffer);
    fs.closeSync(file);
    packer.release();
    pixelMap.release();
    return tempPath;
  }

  private async saveToGallery(): Promise<void> {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const permission: Permissions = 'ohos.permission.WRITE_IMAGEVIDEO';
      const atManager = abilityAccessCtrl.createAtManager();
      const result = await atManager.requestPermissionsFromUser(ctx, [permission]);
      if (result.authResults[0] !== 0) {
        promptAction.showToast({ message: '需要相册权限才能保存' });
        return;
      }

      promptAction.showToast({ message: '正在生成展签…' });
      const tempPath = await this.capturePoster();
      const helper: photoAccessHelper.PhotoAccessHelper = photoAccessHelper.getPhotoAccessHelper(ctx);
      const assetUri: string = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'png');
      const srcFile = fs.openSync(tempPath, fs.OpenMode.READ_ONLY);
      const dstFile = fs.openSync(assetUri, fs.OpenMode.READ_WRITE);
      const stat = fs.statSync(tempPath);
      const buf = new ArrayBuffer(stat.size);
      fs.readSync(srcFile.fd, buf);
      fs.writeSync(dstFile.fd, buf);
      fs.closeSync(srcFile);
      fs.closeSync(dstFile);
      fs.unlinkSync(tempPath);
      promptAction.showToast({ message: '已保存到相册' });
    } catch (e) {
      const errMsg = (e as Record<string, Object>)['message'] as string || '未知错误';
      const errCode = (e as Record<string, Object>)['code'] as number || 0;
      console.error(`ExhibitionLabel saveToGallery error: code=${errCode}, msg=${errMsg}`);
      promptAction.showToast({ message: `保存失败(${errCode})：${errMsg}` });
    }
  }

  private async share(): Promise<void> {
    try {
      promptAction.showToast({ message: '正在生成展签…' });
      const tempPath = await this.capturePoster();
      const ctx = getContext(this) as common.UIAbilityContext;
      await VideoExportService.shareFile(ctx, tempPath, 'image/png');
    } catch (e) {
      const errMsg = (e as Record<string, Object>)['message'] as string || '未知错误';
      console.error('ExhibitionLabel share error:', errMsg);
      promptAction.showToast({ message: `分享失败：${errMsg}` });
    }
  }
}
