import { promptAction, router } from '@kit.ArkUI';
import { common, Want } from '@kit.AbilityKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { BackupService } from '../service/BackupService';

/**
 * 华为云空间备份引导页
 *
 * 壶记数据备份走系统级 BackupExtensionAbility, OS 自动把数据传到用户自己的华为云空间。
 * 这个页面只做三件事:
 *   1. 向用户说明自动备份的原理(用你自己的华为云配额, 无需付费)
 *   2. 提供「前往系统设置」按钮引导用户第一次开启
 *   3. 提供「立即导出 ZIP」作为离线手动备份的补充
 */

@Entry
@Component
struct CloudBackupPage {
  @State potCount: number = 0;
  @State recordCount: number = 0;
  @State exportBusy: boolean = false;
  @State exportProgress: string = '';

  aboutToAppear(): void {
    this.potCount = PotRepository.getInstance().count();
    this.recordCount = RecordRepository.getInstance().countAll();
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '华为云空间备份' });

      Scroll() {
        Column() {
          this.CloudHeader();
          this.IntroCard();
          this.DataSummary();
          this.PrimaryAction();
          this.StepsCard();
          this.ManualBackupAction();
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

  @Builder
  CloudHeader() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(80)
          .height(80)
          .borderRadius(40)
          .linearGradient({
            angle: 135,
            colors: [['#2A5D8F', 0], ['#1A3D5C', 1]]
          })
          .opacity(0.3);
        Text('☁')
          .fontSize(40)
          .fontColor(HuJiColor.BRAND_ACCENT);
      }
      .margin({ top: HuJiSize.SPACE_XXXL });

      Text('自动备份到你的华为云空间')
        .fontSize(HuJiSize.FONT_TITLE_M)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_L });

      Text('使用你自己的华为账号配额 · 开发者零获取')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ top: HuJiSize.SPACE_S });
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center);
  }

  @Builder
  IntroCard() {
    Column() {
      this.InfoRow('🔒', '你的数据归你所有', '备份直接进入你自己的华为账号云空间,扣用户配额,开发者看不到也碰不到。');
      Divider().color(HuJiColor.DIVIDER).margin({ left: 48 });
      this.InfoRow('↻', '系统自动同步', '开启后 OS 会在插电 + Wi-Fi 空闲时自动增量备份,无需手动操作。');
      Divider().color(HuJiColor.DIVIDER).margin({ left: 48 });
      this.InfoRow('◆', '换机一键恢复', '新设备登录同一华为账号,重装壶记后数据自动回来。');
    }
    .width('92%')
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .padding({ top: HuJiSize.SPACE_S, bottom: HuJiSize.SPACE_S })
    .margin({ top: HuJiSize.SPACE_XXL })
    .alignSelf(ItemAlign.Center);
  }

  @Builder
  InfoRow(icon: string, title: string, desc: string) {
    Row() {
      Text(icon)
        .fontSize(22)
        .width(40)
        .textAlign(TextAlign.Center)
        .fontColor(HuJiColor.BRAND_ACCENT);
      Column() {
        Text(title)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD);
        Text(desc)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .lineHeight(18)
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);
    }
    .width('100%')
    .padding({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L, top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });
  }

  @Builder
  DataSummary() {
    Row() {
      Text('本地数据')
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .layoutWeight(1);
      Text(`${this.potCount} 把壶 · ${this.recordCount} 条记录`)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_PRIMARY);
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }

  @Builder
  PrimaryAction() {
    Button('前往系统设置开启自动备份')
      .width('92%')
      .height(48)
      .fontSize(HuJiSize.FONT_BODY_L)
      .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
      .fontColor(HuJiColor.TEXT_INVERSE)
      .backgroundColor(HuJiColor.BRAND_ACCENT)
      .borderRadius(24)
      .margin({ top: HuJiSize.SPACE_XXL })
      .onClick(() => this.openSystemSettings());
  }

  @Builder
  StepsCard() {
    Column() {
      Text('操作步骤')
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ bottom: HuJiSize.SPACE_M });

      this.StepRow(1, '打开系统「设置」');
      this.StepRow(2, '点顶部的华为账号头像');
      this.StepRow(3, '进入「云空间」→「应用数据备份」');
      this.StepRow(4, '找到「壶记」打开开关');
      this.StepRow(5, '首次同步建议点「立即备份」');
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor('#1AB8743D')
    .borderRadius(HuJiSize.RADIUS_L)
    .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }

  @Builder
  StepRow(idx: number, text: string) {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(20)
          .height(20)
          .borderRadius(10)
          .backgroundColor(HuJiColor.BRAND_ACCENT);
        Text(idx.toString())
          .fontSize(11)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_INVERSE);
      };
      Text(text)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .lineHeight(22)
        .margin({ left: HuJiSize.SPACE_M })
        .layoutWeight(1);
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 });
  }

  @Builder
  ManualBackupAction() {
    Column() {
      Divider()
        .color(HuJiColor.DIVIDER)
        .margin({ top: HuJiSize.SPACE_XXL, bottom: HuJiSize.SPACE_L });

      Text('离线备份(ZIP 文件)')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ bottom: HuJiSize.SPACE_S });

      Button(this.exportBusy ? this.exportProgress : '导出 ZIP 到其他位置')
        .width('92%')
        .height(44)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .backgroundColor('transparent')
        .borderWidth(1)
        .borderColor(HuJiColor.BRAND_ACCENT)
        .borderRadius(22)
        .enabled(!this.exportBusy)
        .onClick(() => this.doExport());

      Text('导出后可手动放进网盘/邮箱/微信收藏等做二次备份')
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ top: HuJiSize.SPACE_S });
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }

  private async openSystemSettings(): Promise<void> {
    const ctx = getContext(this) as common.UIAbilityContext;
    // 直接深链到「应用数据备份」页面目前没有公开 uri, 先尝试系统设置主入口, 失败走兜底提示。
    const want: Want = {
      bundleName: 'com.huawei.hmos.settings',
      abilityName: 'com.huawei.hmos.settings.MainAbility',
    };
    try {
      await ctx.startAbility(want);
      return;
    } catch (_e) { /* fallthrough */ }
    promptAction.showToast({
      message: '请手动打开「设置」→ 华为账号 → 云空间 → 应用数据备份 → 壶记',
      duration: 4000,
    });
  }

  private async doExport(): Promise<void> {
    if (this.exportBusy) return;
    this.exportBusy = true;
    this.exportProgress = '准备导出…';
    const result = await BackupService.getInstance().exportBackup((stage, _pct) => {
      this.exportProgress = stage;
    });
    this.exportBusy = false;
    this.exportProgress = '';
    promptAction.showToast({ message: result.message, duration: 3000 });
  }
}
