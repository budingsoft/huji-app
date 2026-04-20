import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'HuJi.GovCertService';
const DOMAIN = 0x0004;

/**
 * 宜兴/无锡市人社局工艺美术职称评定公示数据
 *
 * 数据源: 宜兴市人民政府官网公示公告 http://www.yixing.gov.cn/rsj/ztzl/zjzl/gsgg/
 * 爬取时间: 2026-04-08
 * 覆盖层级: 初级(宜兴) / 中级(无锡,工艺美术师) / 高级(江苏省)
 * 记录规模: ~2118 条(同一人多年获评作为独立条目)
 *
 * 用途: 工艺师详情页显示「官方公示记录」徽章, 为 craftsmen.json(来自 taohuren.com)
 *      提供政府源背书。默认按姓名检索, 同名冲突由 UI 展示工作单位让用户人工核对。
 *
 * 初始化: EntryAbility.onCreate → GovCertService.getInstance().init(ctx) 异步加载一次,
 *        全内存索引(2118 条 * ~6 字段, 估算 <500KB), 不落地 SQLite。
 */

/** 单条政府公示记录 */
export interface GovCertRecord {
  name: string;
  org: string;             // 工作单位
  qualification: string;   // 资格名称(工艺美术师/助理工艺美术师/高级工艺美术师...)
  publishTime: string;     // 发布时间(YYYY-MM-DD HH:mm:ss)
  sourceTitle: string;     // 公示文章标题
  sourceAgency: string;    // 来源机构(宜兴市人社局 / 无锡市人社局)
  sourceUrl: string;       // 公示原文 URL
  year: number;            // 从发布时间解析的年份, 方便排序
}

/** rawfile/yx_gov.json 原始结构(中文 key) */
interface RawFileSchema {
  records: Record<string, string>[];
}

export class GovCertService {
  private static instance: GovCertService | null = null;

  /** 姓名 → 记录列表, 同名合并到一个数组 */
  private byName: Map<string, GovCertRecord[]> = new Map();
  private totalCount: number = 0;
  private ready: boolean = false;

  static getInstance(): GovCertService {
    if (!GovCertService.instance) {
      GovCertService.instance = new GovCertService();
    }
    return GovCertService.instance;
  }

  async init(ctx: common.UIAbilityContext | common.Context): Promise<void> {
    if (this.ready) return;
    try {
      const resManager = ctx.resourceManager;
      if (!resManager) {
        hilog.warn(DOMAIN, TAG, 'resourceManager unavailable');
        return;
      }
      const bytes = await resManager.getRawFileContent('yx_gov.json');
      const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      const text = decoder.decodeToString(bytes);
      const parsed = JSON.parse(text) as RawFileSchema;
      const raw: Record<string, string>[] = parsed.records ?? [];

      for (let i = 0; i < raw.length; i++) {
        const r = raw[i];
        const name = (r['姓名'] || '').trim();
        if (!name) continue;
        const publishTime = r['发布时间'] || '';
        const record: GovCertRecord = {
          name,
          org: (r['工作单位'] || '').trim(),
          qualification: (r['资格名称'] || '').trim(),
          publishTime,
          sourceTitle: (r['来源标题'] || '').trim(),
          sourceAgency: (r['来源机构'] || '').trim(),
          sourceUrl: (r['来源URL'] || '').trim(),
          year: GovCertService.parseYear(publishTime)
        };
        const existing = this.byName.get(name);
        if (existing) {
          existing.push(record);
        } else {
          this.byName.set(name, [record]);
        }
        this.totalCount++;
      }

      this.ready = true;
      hilog.info(DOMAIN, TAG, 'GovCert loaded: %{public}d records / %{public}d names',
        this.totalCount, this.byName.size);
    } catch (e) {
      const err = e as Error;
      hilog.warn(DOMAIN, TAG, 'GovCert init failed: %{public}s', err.message);
    }
  }

  /** 按姓名查询政府公示记录, 按年份倒序 */
  getByName(name: string): GovCertRecord[] {
    if (!this.ready || !name) return [];
    const list = this.byName.get(name.trim());
    if (!list || list.length === 0) return [];
    return list.slice().sort((a, b) => b.year - a.year);
  }

  hasRecord(name: string): boolean {
    if (!this.ready || !name) return false;
    const list = this.byName.get(name.trim());
    return list !== undefined && list.length > 0;
  }

  isReady(): boolean {
    return this.ready;
  }

  count(): number {
    return this.totalCount;
  }

  nameCount(): number {
    return this.byName.size;
  }

  private static parseYear(publishTime: string): number {
    if (!publishTime) return 0;
    const m = publishTime.match(/^(\d{4})/);
    if (!m) return 0;
    return parseInt(m[1]);
  }
}
