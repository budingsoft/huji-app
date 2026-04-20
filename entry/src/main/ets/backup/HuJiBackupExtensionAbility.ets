import { BackupExtensionAbility, BundleVersion } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'HuJi.Backup';
const DOMAIN = 0x0005;

/**
 * 壶记应用数据备份扩展
 *
 * 触发路径: 用户在「系统设置 → 华为账号 → 云空间 → 应用数据备份」勾选壶记并触发备份/恢复时,
 * OS 会拉起此 ExtensionAbility 并调用 onBackup / onRestore。
 *
 * 数据流向:
 * - 备份: 沙箱内要传的目录由 resources/base/profile/backup_config.json 的 includes/excludes 声明,
 *         OS 自动打包后上传到**用户自己的华为云空间**(扣用户账号配额, 开发者零成本)。
 * - 恢复: OS 已把数据写回应用沙箱, 壶记下次启动时 Repository 自然从 Preferences 加载到最新数据。
 *
 * onBackup / onRestore 默认留空即可 —— 所有文件搬运由 OS 完成, 这里只放日志和可选的恢复后钩子。
 */
export default class HuJiBackupExtensionAbility extends BackupExtensionAbility {
  async onBackup(): Promise<void> {
    hilog.info(DOMAIN, TAG, 'onBackup triggered by system');
  }

  async onRestore(bundleVersion: BundleVersion): Promise<void> {
    hilog.info(DOMAIN, TAG, 'onRestore from version: %{public}s', JSON.stringify(bundleVersion));
  }
}
