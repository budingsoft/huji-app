import { router, promptAction } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { HuJiStorage } from '../service/Storage';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { BackupService } from '../service/BackupService';
import { ReminderService } from '../service/ReminderService';
import { EmbeddingService } from '../service/EmbeddingService';
import { FingerprintService } from '../service/FingerprintService';
import { PotEmbedding } from '../model/Pot';
import { common } from '@kit.AbilityKit';
import { userAuth } from '@kit.UserAuthenticationKit';

@Entry
@Component
struct SettingsPage {
  @State remindEnabled: boolean = true;
  @State remindHour: number = 8;
  @State darkTheme: boolean = true;
  @State backupBusy: boolean = false;
  @State backupProgress: string = '';
  @State rebuildingFp: boolean = false;
  @State rebuildProgress: string = '';
  @State rebuildPercent: number = 0;      // 0-100 百分比
  @State rebuildDone: number = 0;          // 已完成数
  @State rebuildTotal: number = 0;         // 总数
  @State showClearConfirmDialog: boolean = false;
  @State clearConfirmInput: string = '';

  aboutToAppear(): void {
    this.remindEnabled = HuJiStorage.getInstance().getBool('remind_enabled', true);
    this.remindHour = HuJiStorage.getInstance().getNumber('remind_hour', 8);
    this.darkTheme = HuJiStorage.getInstance().getString(HuJiConst.KEY_THEME, 'dark') === 'dark';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // ===== 主内容 =====
      Column() {
        Row().height(44);
        HuJiNavBar({ title: '设置' });

        Scroll() {
        Column() {
          // 主题（暂时屏蔽）
          // this.SectionTitle('外观');
          // Column() {
          //   this.SwitchRow('深色主题', '紫砂质感深色界面', this.darkTheme, async (v: boolean) => {
          //     this.darkTheme = v;
          //     await HuJiStorage.getInstance().setString(HuJiConst.KEY_THEME, v ? 'dark' : 'light');
          //   });
          // }
          // .width('92%')
          // .alignSelf(ItemAlign.Center)
          // .backgroundColor(HuJiColor.SURFACE)
          // .borderRadius(HuJiSize.RADIUS_L);

          // 提醒
          this.SectionTitle('养壶提醒');
          Column() {
            this.SwitchRow('每日打卡提醒', '在固定时间提醒你养壶', this.remindEnabled, async (v: boolean) => {
              this.remindEnabled = v;
              await HuJiStorage.getInstance().setBool('remind_enabled', v);
              await ReminderService.getInstance().refresh();
            });
            Divider().color(HuJiColor.DIVIDER).margin({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            Row() {
              Text('提醒时间')
                .fontSize(HuJiSize.FONT_BODY_L)
                .fontColor(HuJiColor.TEXT_PRIMARY)
                .layoutWeight(1);
              Text(`${this.remindHour.toString().padStart(2, '0')}:00`)
                .fontSize(HuJiSize.FONT_BODY_M)
                .fontColor(HuJiColor.TEXT_TERTIARY);
              Text(' ›')
                .fontSize(18)
                .fontColor(HuJiColor.TEXT_TERTIARY)
                .margin({ left: 4 });
            }
            .width('100%')
            .padding(HuJiSize.SPACE_L)
            .onClick(() => {
              this.cycleHour();
            });
          }
          .width('92%')
          .alignSelf(ItemAlign.Center)
          .backgroundColor(HuJiColor.SURFACE)
          .borderRadius(HuJiSize.RADIUS_L);

          // 数据
          this.SectionTitle('数据');
          Column() {
            this.NormalRow('我的统计', `${PotRepository.getInstance().count()} 壶 / ${RecordRepository.getInstance().countAll()} 次养护`, () => {});
            Divider().color(HuJiColor.DIVIDER).margin({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            this.NormalRow('备份数据', this.backupBusy ? this.backupProgress : '导出为 ZIP 文件', () => this.doExport());
            Divider().color(HuJiColor.DIVIDER).margin({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            this.NormalRow('恢复数据', this.backupBusy ? this.backupProgress : '从 ZIP 文件导入', () => this.doImport());
            Divider().color(HuJiColor.DIVIDER).margin({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            this.NormalRow('☁ 华为云空间自动备份', '使用华为账号云配额', () => {
              router.pushUrl({ url: 'pages/CloudBackupPage' });
            });
            Divider().color(HuJiColor.DIVIDER).margin({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            this.NormalRow('重建藏品识别指纹', this.rebuildingFp
              ? this.rebuildProgress
              : '为所有壶重新生成深度嵌入向量', () => this.rebuildFingerprints());
            Divider().color(HuJiColor.DIVIDER).margin({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            this.DangerRow('清空所有数据', () => this.clearAll());
          }
          .width('92%')
          .alignSelf(ItemAlign.Center)
          .backgroundColor(HuJiColor.SURFACE)
          .borderRadius(HuJiSize.RADIUS_L);

          // 关于
          this.SectionTitle('关于');
          Column() {
            this.NormalRow('版本', 'v' + HuJiConst.APP_VERSION, () => {});
            Divider().color(HuJiColor.DIVIDER).margin({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            this.NormalRow('用户协议', '', () => {
              router.pushUrl({ url: 'pages/AgreementPage', params: { type: 'terms' } });
            });
            Divider().color(HuJiColor.DIVIDER).margin({ left: HuJiSize.SPACE_L, right: HuJiSize.SPACE_L });
            this.NormalRow('隐私政策', '', () => {
              router.pushUrl({ url: 'pages/AgreementPage', params: { type: 'privacy' } });
            });
          }
          .width('92%')
          .alignSelf(ItemAlign.Center)
          .backgroundColor(HuJiColor.SURFACE)
          .borderRadius(HuJiSize.RADIUS_L);

          Row().height(80);
        }
        .width('100%');
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off);
      }
      .width('100%')
      .height('100%')
      .backgroundColor(HuJiColor.BG_PRIMARY);

      // ===== 重建指纹进度遮罩 =====
      if (this.rebuildingFp) {
        this.RebuildOverlay();
      }

      // ===== 清空数据确认遮罩 =====
      if (this.showClearConfirmDialog) {
        this.ClearConfirmOverlay();
      }
    }
    .width('100%')
    .height('100%');
  }

  @Builder
  ClearConfirmOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#CC000000')
        .onClick(() => {
          this.showClearConfirmDialog = false;
          this.clearConfirmInput = '';
        });

      Column({ space: HuJiSize.SPACE_M }) {
        Text('⚠ 危险操作')
          .fontSize(HuJiSize.FONT_TITLE_M)
          .fontColor(HuJiColor.ERROR)
          .fontWeight(FontWeight.Bold);

        Text('所有壶和养护记录将被永久删除，且无法恢复。')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .textAlign(TextAlign.Center);

        Text('请输入「删除」以确认：')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .margin({ top: HuJiSize.SPACE_S });

        TextInput({ placeholder: '在此输入"删除"', text: this.clearConfirmInput })
          .width('100%')
          .height(44)
          .backgroundColor(HuJiColor.BG_PRIMARY)
          .borderRadius(HuJiSize.RADIUS_M)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .placeholderColor(HuJiColor.TEXT_TERTIARY)
          .onChange((value: string) => {
            this.clearConfirmInput = value;
          });

        Row({ space: HuJiSize.SPACE_M }) {
          Button('取消')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .backgroundColor(HuJiColor.BG_PRIMARY)
            .layoutWeight(1)
            .height(40)
            .borderRadius(HuJiSize.RADIUS_M)
            .onClick(() => {
              this.showClearConfirmDialog = false;
              this.clearConfirmInput = '';
            });

          Button('确认清空')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(this.clearConfirmInput === '删除' ? Color.White : HuJiColor.TEXT_TERTIARY)
            .backgroundColor(this.clearConfirmInput === '删除' ? HuJiColor.ERROR : HuJiColor.BG_PRIMARY)
            .layoutWeight(1)
            .height(40)
            .borderRadius(HuJiSize.RADIUS_M)
            .enabled(this.clearConfirmInput === '删除')
            .onClick(() => {
              this.executeClear();
            });
        }
        .width('100%');
      }
      .width('80%')
      .padding(HuJiSize.SPACE_L)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L);
    }
    .width('100%')
    .height('100%');
  }

  @Builder
  RebuildOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      // 遮罩
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#CC000000');

      // 进度卡
      Column() {
        Text('重建藏品指纹')
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .letterSpacing(1);

        Text(this.rebuildTotal > 0
          ? `${this.rebuildDone} / ${this.rebuildTotal}`
          : '准备中…')
          .fontSize(28)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .margin({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });

        // 进度条
        Progress({
          value: this.rebuildPercent,
          total: 100,
          type: ProgressType.Linear
        })
          .color(HuJiColor.BRAND_ACCENT)
          .backgroundColor(HuJiColor.SURFACE_ELEVATED)
          .width('100%')
          .height(6)
          .margin({ bottom: HuJiSize.SPACE_S });

        Text(`${this.rebuildPercent}%`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.BRAND_ACCENT);

        if (this.rebuildProgress) {
          Text(this.rebuildProgress)
            .fontSize(10)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .opacity(0.85)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .margin({ top: HuJiSize.SPACE_M });
        }

        Text('每把壶约 5 秒,请勿退出')
          .fontSize(9)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .opacity(0.6)
          .margin({ top: 6 });
      }
      .width(280)
      .padding(HuJiSize.SPACE_XL)
      .backgroundColor(HuJiColor.SURFACE)
      .borderRadius(HuJiSize.RADIUS_L)
      .border({ width: 0.5, color: HuJiColor.BRAND_DARK })
      .alignItems(HorizontalAlign.Center);
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Block);  // 拦截所有触摸,防止误操作
  }

  private cycleHour(): void {
    const newHour = (this.remindHour + 1) % 24;
    console.info(`HuJi.Settings cycleHour: ${this.remindHour} -> ${newHour}`);
    this.remindHour = newHour;
    HuJiStorage.getInstance().setNumber('remind_hour', newHour);
    if (this.remindEnabled) {
      ReminderService.getInstance().refresh();
    }
  }

  @Builder
  SectionTitle(title: string) {
    Row() {
      Text(title)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY);
    }
    .width('92%')
    .padding({ left: HuJiSize.SPACE_S, top: HuJiSize.SPACE_L, bottom: HuJiSize.SPACE_S })
    .alignSelf(ItemAlign.Center);
  }

  @Builder
  SwitchRow(title: string, sub: string, value: boolean, onChange: (v: boolean) => void) {
    Row() {
      Column() {
        Text(title)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        if (sub) {
          Text(sub)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: 2 });
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      Toggle({ type: ToggleType.Switch, isOn: value })
        .selectedColor(HuJiColor.BRAND_PRIMARY)
        .switchPointColor(HuJiColor.TEXT_PRIMARY)
        .onChange((v: boolean) => onChange(v));
    }
    .width('100%')
    .padding(HuJiSize.SPACE_L);
  }

  @Builder
  NormalRow(title: string, value: string, onTap: () => void) {
    Row() {
      Text(title)
        .fontSize(HuJiSize.FONT_BODY_L)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1);
      Text(value)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_TERTIARY);
      Text(' ›')
        .fontSize(18)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ left: 4 });
    }
    .width('100%')
    .padding(HuJiSize.SPACE_L)
    .onClick(() => onTap());
  }

  @Builder
  DangerRow(title: string, onTap: () => void) {
    Row() {
      Text(title)
        .fontSize(HuJiSize.FONT_BODY_L)
        .fontColor(HuJiColor.ERROR)
        .layoutWeight(1);
    }
    .width('100%')
    .padding(HuJiSize.SPACE_L)
    .onClick(() => onTap());
  }

  private async doExport(): Promise<void> {
    if (this.backupBusy) return;
    this.backupBusy = true;
    this.backupProgress = '准备中…';
    const result = await BackupService.getInstance().exportBackup((stage, _pct) => {
      this.backupProgress = stage;
    });
    this.backupBusy = false;
    this.backupProgress = '';
    promptAction.showToast({ message: result.message, duration: 3000 });
  }

  private async doImport(): Promise<void> {
    if (this.backupBusy) return;
    promptAction.showDialog({
      title: '恢复数据',
      message: '将从 ZIP 备份文件恢复壶和打卡记录。已存在的数据将被覆盖，确认继续？',
      buttons: [
        { text: '取消', color: HuJiColor.TEXT_SECONDARY },
        { text: '确认恢复', color: HuJiColor.BRAND_ACCENT }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        this.backupBusy = true;
        this.backupProgress = '选择文件…';
        const result = await BackupService.getInstance().importBackup((stage, _pct) => {
          this.backupProgress = stage;
        });
        this.backupBusy = false;
        this.backupProgress = '';
        promptAction.showToast({ message: result.message, duration: 3000 });
      }
    }).catch((_e: Error) => {});
  }

  private async rebuildFingerprints(): Promise<void> {
    if (this.rebuildingFp) return;
    try {
      this.rebuildingFp = true;
      this.rebuildProgress = '加载模型…';
      this.rebuildPercent = 0;
      this.rebuildDone = 0;
      this.rebuildTotal = 0;

      // 让 UI 先有一帧时间渲染遮罩
      await new Promise<void>(resolve => setTimeout(resolve, 16));

      const ctx = getContext(this) as common.UIAbilityContext;
      const embedSvc = EmbeddingService.getInstance();
      const embedOk = await embedSvc.init(ctx);

      if (!embedOk) {
        promptAction.showToast({ message: 'DINOv2 模型未就绪,请先放置 pot_embedding.ms 到 rawfile/model/ 下' });
        return;
      }

      const pots = PotRepository.getInstance().list();
      if (pots.length === 0) {
        promptAction.showToast({ message: '壶柜为空' });
        return;
      }

      this.rebuildTotal = pots.length;
      this.rebuildDone = 0;
      this.rebuildPercent = 0;

      let successPots = 0;
      let missingSealPots = 0;
      for (const pot of pots) {
        if (!pot.photos || pot.photos.length === 0) {
          this.rebuildDone++;
          this.rebuildPercent = Math.round((this.rebuildDone / this.rebuildTotal) * 100);
          this.rebuildProgress = `${pot.name} · 无照片`;
          await new Promise<void>(resolve => setTimeout(resolve, 0));
          continue;
        }

        const sealPhoto = pot.photos.find(p => p.angle === 'seal' && p.path);
        if (!sealPhoto) {
          missingSealPots++;
          this.rebuildDone++;
          this.rebuildPercent = Math.round((this.rebuildDone / this.rebuildTotal) * 100);
          this.rebuildProgress = `${pot.name} · 跳过(无底款)`;
          await new Promise<void>(resolve => setTimeout(resolve, 0));
          continue;
        }

        this.rebuildProgress = `正在处理:${pot.name}`;
        // 让 UI 更新文案
        await new Promise<void>(resolve => setTimeout(resolve, 0));

        const vec = await embedSvc.extract(sealPhoto.path);
        if (vec && vec.length > 0) {
          pot.embeddings = [PotEmbedding.create('seal', vec)];
          await PotRepository.getInstance().update(pot);
          successPots++;
        }

        this.rebuildDone++;
        this.rebuildPercent = Math.round((this.rebuildDone / this.rebuildTotal) * 100);
        await new Promise<void>(resolve => setTimeout(resolve, 0));
      }

      // 完成状态短暂停留
      this.rebuildProgress = '完成';
      this.rebuildPercent = 100;
      await new Promise<void>(resolve => setTimeout(resolve, 500));

      const msg = missingSealPots > 0
        ? `完成 · ${successPots}/${pots.length} 把 · ${missingSealPots} 把缺底款`
        : `完成 · ${successPots}/${pots.length} 把`;
      promptAction.showToast({
        message: msg,
        duration: 3500
      });
    } catch (e) {
      const msg = (e as Record<string, Object>)['message'] as string || '未知错误';
      promptAction.showToast({ message: `重建失败:${msg}` });
    } finally {
      this.rebuildingFp = false;
      this.rebuildProgress = '';
      this.rebuildPercent = 0;
      this.rebuildDone = 0;
      this.rebuildTotal = 0;
    }
  }

  private async clearAll(): Promise<void> {
    this.clearConfirmInput = '';
    this.showClearConfirmDialog = true;
  }

  private async executeClear(): Promise<void> {
    this.showClearConfirmDialog = false;
    this.clearConfirmInput = '';

    // 调起系统身份认证（指纹/面容/锁屏密码）
    const authParam: userAuth.AuthParam = {
      challenge: new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8]),
      authType: [userAuth.UserAuthType.FINGERPRINT, userAuth.UserAuthType.FACE, userAuth.UserAuthType.PIN],
      authTrustLevel: userAuth.AuthTrustLevel.ATL3,
    };
    const widgetParam: userAuth.WidgetParam = {
      title: '验证身份以清空数据',
    };

    try {
      const userAuthInstance = userAuth.getUserAuthInstance(authParam, widgetParam);
      userAuthInstance.on('result', {
        onResult: async (result: userAuth.UserAuthResult) => {
          userAuthInstance.off('result');
          if (result.result === userAuth.UserAuthResultCode.SUCCESS) {
            await HuJiStorage.getInstance().clear();
            promptAction.showToast({ message: '已清空,重启应用生效' });
          } else {
            promptAction.showToast({ message: '身份验证未通过,已取消清空' });
          }
        }
      });
      userAuthInstance.start();
    } catch (e) {
      console.error('UserAuth error:', JSON.stringify(e));
      promptAction.showToast({ message: '设备不支持身份验证,已取消操作' });
    }
  }
}
