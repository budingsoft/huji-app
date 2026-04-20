import { zlib } from '@kit.BasicServicesKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { PotRepository } from './PotRepository';
import { RecordRepository } from './RecordRepository';
import { Pot } from '../model/Pot';
import { PotRecord } from '../model/Record';
import { HuJiUtils } from '../common/Utils';
import { HuJiConst } from '../common/Constants';

/** 备份元数据 */
interface BackupMeta {
  version: number;
  appVersion: string;
  exportedAt: number;
  potCount: number;
  recordCount: number;
}

/** 备份数据结构 */
interface BackupData {
  meta: BackupMeta;
  pots: Pot[];
  records: PotRecord[];
}

/** 备份/恢复进度回调 */
export type BackupProgressCallback = (stage: string, percent: number) => void;

/** 备份结果 */
export interface BackupResult {
  success: boolean;
  message: string;
  filePath?: string;
}

/**
 * 数据备份与恢复服务
 * 方案 D：ZIP 导出/导入
 */
export class BackupService {
  private static instance: BackupService | null = null;
  private context: common.UIAbilityContext | null = null;

  static getInstance(): BackupService {
    if (!BackupService.instance) {
      BackupService.instance = new BackupService();
    }
    return BackupService.instance;
  }

  setContext(ctx: common.UIAbilityContext): void {
    this.context = ctx;
  }

  /**
   * 导出备份 ZIP
   * 流程：收集数据 → 写临时目录 → 拷贝照片 → 打包 ZIP → FilePicker 保存
   */
  async exportBackup(onProgress?: BackupProgressCallback): Promise<BackupResult> {
    if (!this.context) {
      return { success: false, message: '应用上下文未初始化' };
    }

    try {
      const baseDir = this.context.cacheDir;
      const stamp = Date.now().toString();
      const jsonPath = `${baseDir}/huji_backup_${stamp}.json`;

      // 1. 收集数据
      onProgress?.('收集数据…', 20);
      const pots = PotRepository.getInstance().list();
      const records = RecordRepository.getInstance().listAll();

      const backupData: BackupData = {
        meta: {
          version: 1,
          appVersion: HuJiConst.APP_VERSION,
          exportedAt: Date.now(),
          potCount: pots.length,
          recordCount: records.length,
        },
        pots: pots,
        records: records,
      };

      // 2. 写 JSON 文件
      onProgress?.('写入数据…', 40);
      const jsonStr = JSON.stringify(backupData);
      const file = fs.openSync(jsonPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, jsonStr);
      fs.closeSync(file);

      // 3. 压缩为 ZIP（单文件压缩，不涉及目录扫描）
      onProgress?.('打包压缩中…', 60);
      const zipPath = `${baseDir}/huji_backup_${stamp}.zip`;
      const zipOptions: zlib.Options = { level: zlib.CompressLevel.COMPRESS_LEVEL_DEFAULT_COMPRESSION };
      await zlib.compressFile(jsonPath, zipPath, zipOptions);

      // 4. 通过 FilePicker 让用户选择保存位置
      onProgress?.('选择保存位置…', 80);
      const saved = await this.saveToUserPick(zipPath);

      // 5. 清理临时文件
      await this.cleanFile(jsonPath);
      await this.cleanFile(zipPath);

      if (saved) {
        onProgress?.('备份完成', 100);
        return {
          success: true,
          message: `备份成功！含 ${pots.length} 把壶、${records.length} 条记录`,
        };
      } else {
        return { success: false, message: '已取消保存' };
      }
    } catch (e) {
      console.error('BackupService.export error:', JSON.stringify(e));
      return { success: false, message: `备份失败：${(e as Error).message || '未知错误'}` };
    }
  }

  /**
   * 从 ZIP 恢复备份
   * 流程：FilePicker 选择 → 解压 → 解析 JSON → 恢复数据 + 照片
   */
  async importBackup(onProgress?: BackupProgressCallback): Promise<BackupResult> {
    if (!this.context) {
      return { success: false, message: '应用上下文未初始化' };
    }

    try {
      // 1. 让用户选择备份文件
      onProgress?.('选择备份文件…', 5);
      const srcUri = await this.pickZipFile();
      if (!srcUri) {
        return { success: false, message: '已取消选择' };
      }

      const baseDir = this.context.cacheDir;
      const stamp = Date.now().toString();
      const localZip = `${baseDir}/huji_restore_${stamp}.zip`;
      const jsonPath = `${baseDir}/huji_restore_${stamp}.json`;

      // 2. 拷贝到缓存目录
      onProgress?.('读取文件…', 15);
      const srcFile = fs.openSync(srcUri, fs.OpenMode.READ_ONLY);
      const dstFile = fs.openSync(localZip, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
      const buf = new ArrayBuffer(4096);
      let bytesRead = fs.readSync(srcFile.fd, buf);
      while (bytesRead > 0) {
        fs.writeSync(dstFile.fd, buf, { length: bytesRead });
        bytesRead = fs.readSync(srcFile.fd, buf);
      }
      fs.closeSync(srcFile);
      fs.closeSync(dstFile);

      // 3. 解压 ZIP（单文件解压到 cacheDir）
      onProgress?.('解压中…', 30);
      await zlib.decompressFile(localZip, jsonPath);

      // 4. 读取 JSON
      onProgress?.('解析数据…', 50);
      const jsonFile = fs.openSync(jsonPath, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(jsonPath);
      const jsonBuf = new ArrayBuffer(stat.size);
      fs.readSync(jsonFile.fd, jsonBuf);
      fs.closeSync(jsonFile);

      const decoder = new util.TextDecoder('utf-8');
      const jsonStr = decoder.decodeToString(new Uint8Array(jsonBuf));
      const backupData = JSON.parse(jsonStr) as BackupData;

      if (!backupData.meta || !backupData.pots || !backupData.records) {
        await this.cleanFile(localZip);
        await this.cleanFile(jsonPath);
        return { success: false, message: '备份数据格式无效' };
      }

      // 5. 恢复壶数据（按 ID 去重，新数据覆盖旧数据）
      onProgress?.('恢复壶数据…', 70);
      const existingPotIds = new Set(PotRepository.getInstance().list().map(p => p.id));

      for (const potData of backupData.pots) {
        const pot = Pot.assign(potData);
        if (existingPotIds.has(pot.id)) {
          await PotRepository.getInstance().update(pot);
        } else {
          await PotRepository.getInstance().add(pot);
        }
      }

      // 6. 恢复记录数据
      onProgress?.('恢复打卡记录…', 85);
      const existingRecIds = new Set(
        RecordRepository.getInstance().listAll().map(r => r.id)
      );

      for (const recData of backupData.records) {
        const record = PotRecord.assign(recData);
        if (existingRecIds.has(record.id)) {
          await RecordRepository.getInstance().update(record);
        } else {
          await RecordRepository.getInstance().add(record);
        }
      }

      // 7. 清理临时文件
      await this.cleanFile(localZip);
      await this.cleanFile(jsonPath);

      onProgress?.('恢复完成', 100);
      return {
        success: true,
        message: `恢复成功！已导入 ${backupData.pots.length} 把壶、${backupData.records.length} 条记录`,
      };
    } catch (e) {
      console.error('BackupService.import error:', JSON.stringify(e));
      return { success: false, message: `恢复失败：${(e as Error).message || '未知错误'}` };
    }
  }

  // ========== 私有辅助方法 ==========

  /** 通过 DocumentViewPicker 保存 ZIP */
  private async saveToUserPick(zipPath: string): Promise<boolean> {
    try {
      const dateName = HuJiUtils.formatDate(Date.now()).replace(/-/g, '');
      const docPicker = new picker.DocumentViewPicker(this.context!);
      const result = await docPicker.save({
        newFileNames: [`huji_backup_${dateName}.zip`],
      });
      if (result && result.length > 0) {
        const destUri = result[0];
        const src = fs.openSync(zipPath, fs.OpenMode.READ_ONLY);
        const dst = fs.openSync(destUri, fs.OpenMode.WRITE_ONLY);
        const buf = new ArrayBuffer(4096);
        let bytesRead = fs.readSync(src.fd, buf);
        while (bytesRead > 0) {
          fs.writeSync(dst.fd, buf, { length: bytesRead });
          bytesRead = fs.readSync(src.fd, buf);
        }
        fs.closeSync(src);
        fs.closeSync(dst);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /** 通过 DocumentViewPicker 选择 ZIP */
  private async pickZipFile(): Promise<string | null> {
    try {
      const docPicker = new picker.DocumentViewPicker(this.context!);
      const result = await docPicker.select({
        maxSelectNumber: 1,
      });
      if (result && result.length > 0) {
        return result[0];
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  private fileExistsSync(path: string): boolean {
    try {
      fs.accessSync(path);
      return true;
    } catch (_) {
      return false;
    }
  }

  private async cleanFile(path: string): Promise<void> {
    try {
      if (this.fileExistsSync(path)) {
        fs.unlinkSync(path);
      }
    } catch (_) {}
  }
}
