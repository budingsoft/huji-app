import { router, promptAction, componentSnapshot } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common, abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { VideoExportService } from '../service/VideoExportService';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiUtils } from '../common/Utils';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { PotNumbering } from '../common/PotNumbering';
import { Pot } from '../model/Pot';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { UserService } from '../service/UserService';
import { VipGuard } from '../service/VipGuard';

/**
 * 数字壶藏证书
 * 会员专属功能 — 为每一把壶生成可分享的精致证书
 */
@Entry
@Component
struct CertificatePage {
  @State pot: Pot | null = null;
  @State records: number = 0;
  @State daysOwned: number = 0;
  @State regNumber: string = '';      // 入库编号 HJ-YYMMDD-NN（与壶柜一致）
  @State registryCode: string = '';   // 壶籍码（指纹前 6 位派生，与壶柜一致）
  @State fingerprint: string = '';    // 完整数字指纹（16 位 hex）
  @State qrContent: string = '';      // 二维码承载的证书内容

  aboutToAppear(): void {
    if (!VipGuard.canUsePremium()) {
      VipGuard.showPremiumPaywall('数字壶藏证书');
      router.back();
      return;
    }
    const params = router.getParams() as Record<string, string>;
    const potId = params?.potId;
    if (potId) {
      this.pot = PotRepository.getInstance().findById(potId);
      if (this.pot) {
        this.records = RecordRepository.getInstance().countByPot(potId);
        this.daysOwned = HuJiUtils.daysBetween(this.pot.createdAt, Date.now()) + 1;
        this.regNumber = this.pot.registrationNumber;
        this.fingerprint = this.pot.primaryFingerprint || this.pot.fingerprint;
        // 壶籍码：优先直接用壶上已持久化的 registryCode；否则现场从指纹派生
        this.registryCode = this.pot.registryCode
          || (this.fingerprint ? PotNumbering.genRegistryCode(this.fingerprint) : '');
        this.qrContent = this.buildQrContent();
      }
    }
  }

  /** 格式化完整指纹：16 位 hex → XXXX·XXXX·XXXX·XXXX，作防伪签名显示 */
  private formatFingerprint(fp: string): string {
    if (!fp) return '';
    const up = fp.toUpperCase();
    const parts: string[] = [];
    for (let i = 0; i < up.length; i += 4) {
      parts.push(up.substring(i, i + 4));
    }
    return parts.join('·');
  }

  /**
   * 构造二维码内容：huji:// 深链 URL。
   * - 已安装壶记 App：系统按 module.json5 中的 skill 匹配，拉起 App → PotDetailPage
   * - 未安装：扫码显示 URL 文本，用户可感知品牌
   */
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
      HuJiNavBar({ title: '壶藏证书' });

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
            this.Certificate();
            Row().height(HuJiSize.SPACE_XL);

            // 操作按钮
            Row() {
              this.ActionButton('保存到相册', '⬇', () => this.saveToGallery());
              Blank().width(12);
              this.ActionButton('分享', '→', () => this.share());
            }
            .width('92%')
            .alignSelf(ItemAlign.Center);

            Row().height(HuJiSize.SPACE_L);
            Text('证书由壶记 App 数字签发,入库编号与数字指纹唯一不可篡改')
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
  Certificate() {
    Column() {
      // 顶部装饰条
      Row()
        .width('100%')
        .height(8)
        .linearGradient({
          angle: 90,
          colors: [['#D4AF7A', 0], ['#B8743D', 0.5], ['#D4AF7A', 1]]
        });

      // 主体
      Column() {
        // Logo 区
        Column() {
          Text('壶 记')
            .fontSize(20)
            .letterSpacing(8)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .fontWeight(HuJiFont.WEIGHT_BOLD);
          Row()
            .width(50)
            .height(1)
            .backgroundColor(HuJiColor.BRAND_PRIMARY)
            .opacity(0.6)
            .margin({ top: 8 });
          Text('数字壶藏证书')
            .fontSize(13)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .letterSpacing(2)
            .margin({ top: 8 });
        }
        .alignItems(HorizontalAlign.Center)
        .padding({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_L });

        // 装饰圆环 + 封面
        Stack({ alignContent: Alignment.Center }) {
          Circle({ width: 130, height: 130 })
            .fill('#00000000')
            .stroke(HuJiColor.BRAND_ACCENT)
            .strokeWidth(0.8)
            .opacity(0.5);
          Circle({ width: 110, height: 110 })
            .fill('#00000000')
            .stroke(HuJiColor.BRAND_PRIMARY)
            .strokeWidth(0.5)
            .opacity(0.4);
          if (this.pot!.coverPath) {
            Image(this.pot!.coverPath)
              .width(96)
              .height(96)
              .borderRadius(48)
              .clip(true)
              .objectFit(ImageFit.Cover)
              .border({ width: 1, color: HuJiColor.BRAND_ACCENT })
              .backgroundColor(HuJiColor.SURFACE);
          } else {
            Text(this.pot!.name.charAt(0))
              .fontSize(72)
              .fontWeight(HuJiFont.WEIGHT_BOLD)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .opacity(0.95);
          }
        }
        .margin({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_L });

        // 壶名
        Text(this.pot!.name)
          .fontSize(28)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .margin({ bottom: 4 });

        Text(`${this.pot!.shape || ''} · ${this.pot!.clay || ''}`)
          .fontSize(13)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .margin({ bottom: HuJiSize.SPACE_L });

        // 信息卡
        Column() {
          this.InfoLine('作        者', this.pot!.author || '—');
          this.InfoLine('容        量', this.pot!.capacityMl > 0 ? `${this.pot!.capacityMl} ml` : '—');
          this.InfoLine('入藏日期', HuJiUtils.formatDateDot(this.pot!.createdAt));
          this.InfoLine('累计养护', `${this.records} 次`);
          this.InfoLine('相伴时光', `${this.daysOwned} 天`);
        }
        .width('80%')
        .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });

        // 防伪签名区：入库编号 + 壶籍码 + 完整数字指纹（与壶柜/壶详情保持一致）
        Column() {
          Row()
            .width('60%')
            .height(0.5)
            .backgroundColor(HuJiColor.DIVIDER)
            .margin({ bottom: HuJiSize.SPACE_M });

          Row() {
            Column() {
              Text('入库编号')
                .fontSize(10)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .letterSpacing(1);
              Text(this.regNumber || '—')
                .fontSize(13)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .letterSpacing(1)
                .margin({ top: 4 });
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start);

            Column() {
              Text('壶籍码')
                .fontSize(10)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .letterSpacing(1);
              Text(this.registryCode ? `HJ·${this.registryCode}` : '—')
                .fontSize(13)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .letterSpacing(1)
                .margin({ top: 4 });
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.End);
          }
          .width('72%');

          if (this.fingerprint) {
            Column() {
              Text('数字指纹')
                .fontSize(10)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .letterSpacing(1);
              Text(this.formatFingerprint(this.fingerprint))
                .fontSize(11)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .opacity(0.85)
                .letterSpacing(1.2)
                .margin({ top: 4 });
            }
            .alignItems(HorizontalAlign.Center)
            .margin({ top: HuJiSize.SPACE_M });
          }

          // 二维码：承载壶的基本信息 + 编号 + 指纹
          if (this.qrContent) {
            Column() {
              Column() {
                QRCode(this.qrContent)
                  .color('#1A0E08')
                  .backgroundColor('#F5E9D3')
                  .width(108)
                  .height(108);
              }
              .padding(8)
              .backgroundColor('#F5E9D3')
              .borderRadius(6)
              .border({ width: 1, color: HuJiColor.BRAND_ACCENT });

              Text('扫码查验 · 壶记数字证书')
                .fontSize(9)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .letterSpacing(1)
                .margin({ top: 6 });
            }
            .alignItems(HorizontalAlign.Center)
            .margin({ top: HuJiSize.SPACE_L });
          }
        }
        .alignItems(HorizontalAlign.Center)
        .margin({ top: HuJiSize.SPACE_M });

        // 落款
        Column() {
          Text('壶记 · HuJi')
            .fontSize(11)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .opacity(0.7);
          Text(`签发于 ${HuJiUtils.formatDateDot(Date.now())}`)
            .fontSize(10)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .opacity(0.6)
            .margin({ top: 2 });
        }
        .alignItems(HorizontalAlign.Center)
        .padding({ top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_XL });
      }
      .width('100%')
      .linearGradient({
        angle: 160,
        colors: [['#1A0E08', 0], ['#221912', 0.5], ['#0F0B08', 1]]
      });

      // 底部装饰条
      Row()
        .width('100%')
        .height(8)
        .linearGradient({
          angle: 90,
          colors: [['#D4AF7A', 0], ['#B8743D', 0.5], ['#D4AF7A', 1]]
        });
    }
    .width('92%')
    .borderRadius(HuJiSize.RADIUS_L)
    .clip(true)
    .border({ width: 1, color: HuJiColor.BRAND_DARK })
    .alignSelf(ItemAlign.Center)
    .id('certificateCard');
  }

  @Builder
  InfoLine(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(11)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .letterSpacing(1)
        .width(70);
      Text(':')
        .fontSize(11)
        .fontColor(HuJiColor.TEXT_TERTIARY);
      Text(value)
        .fontSize(13)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1)
        .margin({ left: HuJiSize.SPACE_M });
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 });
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

  /** 将证书截图保存为沙箱内临时文件，返回路径 */
  private async captureCertificate(): Promise<string> {
    const pixelMap: image.PixelMap = await componentSnapshot.get('certificateCard');
    const ctx = getContext(this) as common.UIAbilityContext;
    const tempPath = `${ctx.tempDir}/certificate_${Date.now()}.png`;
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

  /** 保存证书到相册 */
  private async saveToGallery(): Promise<void> {
    try {
      // 请求相册写入权限
      const ctx = getContext(this) as common.UIAbilityContext;
      const permission: Permissions = 'ohos.permission.WRITE_IMAGEVIDEO';
      const atManager = abilityAccessCtrl.createAtManager();
      const result = await atManager.requestPermissionsFromUser(ctx, [permission]);
      if (result.authResults[0] !== 0) {
        promptAction.showToast({ message: '需要相册权限才能保存' });
        return;
      }

      promptAction.showToast({ message: '正在保存…' });
      const tempPath = await this.captureCertificate();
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
      console.error(`saveToGallery error: code=${errCode}, msg=${errMsg}`);
      promptAction.showToast({ message: `保存失败(${errCode})：${errMsg}` });
    }
  }

  /** 分享证书图片（复用 VideoExportService.shareFile） */
  private async share(): Promise<void> {
    try {
      promptAction.showToast({ message: '正在准备…' });
      const tempPath = await this.captureCertificate();
      const ctx = getContext(this) as common.UIAbilityContext;
      await VideoExportService.shareFile(ctx, tempPath, 'image/png');
    } catch (e) {
      const errMsg = (e as Record<string, Object>)['message'] as string || '未知错误';
      console.error('share error:', errMsg);
      promptAction.showToast({ message: `分享失败：${errMsg}` });
    }
  }
}
