import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';
import { UserService } from '../service/UserService';
import { CraftsmanData } from '../service/CraftsmanData';
import { GovCertService } from '../service/GovCertService';
import { BackupService } from '../service/BackupService';
import { ReminderService } from '../service/ReminderService';
import { PaymentService } from '../service/PaymentService';
import { AIPotService } from '../service/AIPotService';
import { HuJiConst } from '../common/Constants';
import { KnowledgeGraphService } from '../service/KnowledgeGraphService';
import { EmbeddingService } from '../service/EmbeddingService';
import { VideoExportService, ExportProgress } from '../service/VideoExportService';
import { DeepLink } from '../common/DeepLink';

const TAG = 'HuJi.EntryAbility';
const DOMAIN = 0x0001;

export default class EntryAbility extends UIAbility {
  private windowStage: window.WindowStage | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    hilog.info(DOMAIN, TAG, 'EntryAbility onCreate');
    // 初始化全局刷新信号（AppStorage 跨组件通信）
    AppStorage.setOrCreate('globalRefreshKey', 0);
    // 初始化仓库与用户
    PotRepository.getInstance().init(this.context);
    RecordRepository.getInstance().init(this.context);
    UserService.getInstance().init(this.context);
    BackupService.getInstance().setContext(this.context);
    // 云备份改走系统级 BackupExtensionAbility, 用户在系统设置勾选应用后由 OS 自动传到用户华为云空间,
    // 本进程不再持有云备份上下文。
    // 初始化支付服务 + 恢复购买状态
    PaymentService.getInstance().setContext(this.context);
    PaymentService.getInstance().checkEnvironment().then(async (available) => {
      if (available) {
        await PaymentService.getInstance().restorePurchases();
      }
    }).catch((e: Error) => {
      hilog.warn(DOMAIN, TAG, 'Payment init skipped: %{public}s', e.message);
    });
    // 初始化每日打卡提醒
    ReminderService.getInstance().refresh().catch((e: Error) => {
      hilog.warn(DOMAIN, TAG, 'Reminder init skipped: %{public}s', e.message);
    });
    // 初始化 AI 识壶服务
    if (HuJiConst.AI_API_KEY) {
      AIPotService.getInstance().setApiKey(HuJiConst.AI_API_KEY);
    }
    // 初始化知识图谱 SQLite
    KnowledgeGraphService.getInstance().init(this.context).catch((e: Error) => {
      hilog.warn(DOMAIN, TAG, 'KnowledgeGraph init skipped: %{public}s', e.message);
    });
    // 异步加载工艺师数据库(rawfile)
    CraftsmanData.init(this.context).catch((e: Error) => {
      hilog.warn(DOMAIN, TAG, 'CraftsmanData init err %{public}s', e.message);
    });
    // 异步加载宜兴/无锡市政府工艺美术职称评定公示数据
    GovCertService.getInstance().init(this.context).catch((e: Error) => {
      hilog.warn(DOMAIN, TAG, 'GovCert init err %{public}s', e.message);
    });
    // 异步加载 DINOv2 深度特征模型 — 模型缺失时静默降级为 dHash 模式
    EmbeddingService.getInstance().init(this.context).then((ok: boolean) => {
      hilog.info(DOMAIN, TAG, 'EmbeddingService init: %{public}s', ok ? 'ready' : 'fallback to dHash');
    }).catch((e: Error) => {
      hilog.warn(DOMAIN, TAG, 'EmbeddingService init err %{public}s', e.message);
    });

    // CLI: hdc shell aa start -a EntryAbility -b com.budinginfo.huji --ps action encode_mp4
    // 延迟执行，避免 onCreate 阶段 hilog socket overflow
    const params = want.parameters;
    if (params) {
      const action = params['action'] as string;
      if (action === 'encode_mp4') {
        setTimeout(() => {
          hilog.info(DOMAIN, TAG, 'CLI: encode_mp4 triggered');
          this.cliEncodeMp4();
        }, 3000);
      }
    }

    // 冷启动 deep link：记录 pending potId，SplashPage 会消费
    const potId = DeepLink.resolvePotId(want.uri || '');
    if (potId) {
      AppStorage.setOrCreate('pendingDeepLinkPotId', potId);
      hilog.info(DOMAIN, TAG, 'DeepLink cold start -> %{public}s', potId);
    }
  }

  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    const params = want.parameters;
    if (params) {
      const action = params['action'] as string;
      if (action === 'encode_mp4') {
        hilog.info(DOMAIN, TAG, 'CLI: encode_mp4 via onNewWant');
        this.cliEncodeMp4();
      }
    }

    // 热启动 deep link：直接通过 UIContext 跳转
    const potId = DeepLink.resolvePotId(want.uri || '');
    if (potId && this.windowStage) {
      try {
        const win = this.windowStage.getMainWindowSync();
        win.getUIContext().getRouter().pushUrl({
          url: 'pages/PotDetailPage',
          params: { potId }
        }).catch((e: Error) => {
          hilog.warn(DOMAIN, TAG, 'DeepLink pushUrl err %{public}s', e.message);
        });
        hilog.info(DOMAIN, TAG, 'DeepLink hot start -> %{public}s', potId);
      } catch (e) {
        const err = e as Error;
        hilog.warn(DOMAIN, TAG, 'DeepLink hot start failed %{public}s', err.message);
      }
    } else if (potId) {
      // windowStage 还没准备好，退回冷启动路径
      AppStorage.setOrCreate('pendingDeepLinkPotId', potId);
    }
  }

  private async cliEncodeMp4(): Promise<void> {
    try {
      // 找第一把有记录的壶
      const pots = PotRepository.getInstance().list();
      if (pots.length === 0) {
        hilog.error(DOMAIN, TAG, 'CLI: no pots found');
        return;
      }
      const pot = pots[0];
      const records = RecordRepository.getInstance().listByPot(pot.id);
      if (records.length === 0) {
        hilog.error(DOMAIN, TAG, 'CLI: no records for pot %{public}s', pot.name);
        return;
      }

      hilog.info(DOMAIN, TAG, 'CLI: encoding %{public}d images for pot %{public}s', records.length, pot.name);

      const outputPath = await VideoExportService.exportToMp4(
        this.context,
        pot,
        records,
        (p: ExportProgress) => {
          hilog.info(DOMAIN, TAG, 'CLI: progress %{public}d/%{public}d %{public}s',
            p.current, p.total, p.message);
        }
      );
      hilog.info(DOMAIN, TAG, 'CLI: MP4 done -> %{public}s', outputPath);
    } catch (e) {
      const err = e as Error;
      hilog.error(DOMAIN, TAG, 'CLI: encode failed: %{public}s', err.message);
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, TAG, 'onWindowStageCreate');
    this.windowStage = windowStage;
    windowStage.loadContent('pages/SplashPage', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'load content failed: %{public}s', JSON.stringify(err));
        return;
      }
      // 全屏沉浸
      const win = windowStage.getMainWindowSync();
      win.setWindowLayoutFullScreen(true).catch((e: Error) => {
        hilog.warn(DOMAIN, TAG, 'fullscreen err %{public}s', e.message);
      });
      win.setWindowSystemBarProperties({
        statusBarContentColor: '#F5EEE3',
        navigationBarContentColor: '#F5EEE3'
      }).catch((e: Error) => {
        hilog.warn(DOMAIN, TAG, 'statusbar err %{public}s', e.message);
      });
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'onBackground');
  }
}
