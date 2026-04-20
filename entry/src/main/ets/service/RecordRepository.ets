import { common } from '@kit.AbilityKit';
import { PotRecord } from '../model/Record';
import { HuJiStorage } from './Storage';
import { HuJiConst } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';

/** 打卡记录仓库 */
export class RecordRepository {
  private static instance: RecordRepository | null = null;
  private records: PotRecord[] = [];
  private inited: boolean = false;

  static getInstance(): RecordRepository {
    if (!RecordRepository.instance) {
      RecordRepository.instance = new RecordRepository();
    }
    return RecordRepository.instance;
  }

  async init(ctx: common.UIAbilityContext | common.Context): Promise<void> {
    if (this.inited) return;
    await HuJiStorage.getInstance().init(ctx);
    const raw = HuJiStorage.getInstance().getString(HuJiConst.KEY_RECORDS, '[]');
    this.records = HuJiUtils.safeJson<PotRecord[]>(raw, []).map(r => PotRecord.assign(r));
    if (this.records.length === 0 && !HuJiStorage.getInstance().getBool('records_seeded', false)) {
      await this.seedDemo();
      await HuJiStorage.getInstance().setBool('records_seeded', true);
    }
    this.inited = true;
  }

  private async seedDemo(): Promise<void> {
    // 不依赖 PotRepository 的具体 id,创建 30 天的示例(空 potId,后续按需挂载)
    const now = Date.now();
    for (let i = 30; i >= 0; i--) {
      const r = new PotRecord();
      r.id = HuJiUtils.uuid();
      r.potId = '';
      r.note = i % 5 === 0 ? '今日泡了一道老白茶,温润生光。' : '';
      r.tea = ['白茶', '生普', '岩茶', '红茶'][i % 4];
      r.mood = ['惬意', '专注', '安宁', '欣喜'][i % 4];
      r.createdAt = now - i * 86400000;
      this.records.push(r);
    }
    await this.save();
  }

  /** 列出某把壶的所有打卡(按时间降序) */
  listByPot(potId: string): PotRecord[] {
    return this.records
      .filter(r => r.potId === potId)
      .sort((a, b) => b.createdAt - a.createdAt);
  }

  /** 全部记录 */
  listAll(): PotRecord[] {
    return this.records.slice().sort((a, b) => b.createdAt - a.createdAt);
  }

  countByPot(potId: string): number {
    return this.records.filter(r => r.potId === potId).length;
  }

  /** 某把壶最近一次打卡时间戳;若从未打卡返回 0 */
  latestTsOfPot(potId: string): number {
    let ts = 0;
    for (const r of this.records) {
      if (r.potId === potId && r.createdAt > ts) ts = r.createdAt;
    }
    return ts;
  }

  countAll(): number {
    return this.records.length;
  }

  /** 今天是否打卡过 */
  hasTodayRecord(): boolean {
    const now = Date.now();
    return this.records.some(r => HuJiUtils.isSameDay(r.createdAt, now));
  }

  /** 某把壶今天是否打卡过 */
  findById(id: string): PotRecord | undefined {
    return this.records.find(r => r.id === id);
  }

  hasTodayRecordOfPot(potId: string): boolean {
    const now = Date.now();
    return this.records.some(r => r.potId === potId && HuJiUtils.isSameDay(r.createdAt, now));
  }

  /** 计算连续打卡天数 */
  computeStreak(): number {
    if (this.records.length === 0) return 0;
    const days = new Set<string>();
    for (const r of this.records) {
      days.add(HuJiUtils.formatDate(r.createdAt));
    }
    let streak = 0;
    let cursor = Date.now();
    while (true) {
      const key = HuJiUtils.formatDate(cursor);
      if (days.has(key)) {
        streak++;
        cursor -= 86400000;
      } else {
        break;
      }
    }
    return streak;
  }

  /** 最近 N 天打卡情况(返回每日 0 或 1) */
  recentDayMatrix(n: number): number[] {
    const arr: number[] = [];
    const days = new Set<string>();
    for (const r of this.records) days.add(HuJiUtils.formatDate(r.createdAt));
    const now = Date.now();
    for (let i = n - 1; i >= 0; i--) {
      const key = HuJiUtils.formatDate(now - i * 86400000);
      arr.push(days.has(key) ? 1 : 0);
    }
    return arr;
  }

  async add(record: PotRecord): Promise<PotRecord> {
    if (!record.id) record.id = HuJiUtils.uuid();
    if (!record.createdAt) record.createdAt = Date.now();
    this.records.push(record);
    await this.save();
    return record;
  }

  async update(record: PotRecord): Promise<void> {
    const idx = this.records.findIndex(r => r.id === record.id);
    if (idx >= 0) {
      this.records[idx] = record;
      await this.save();
    }
  }

  async remove(id: string): Promise<void> {
    this.records = this.records.filter(r => r.id !== id);
    await this.save();
  }

  async removeByPot(potId: string): Promise<void> {
    this.records = this.records.filter(r => r.potId !== potId);
    await this.save();
  }

  private async save(): Promise<void> {
    await HuJiStorage.getInstance().setString(HuJiConst.KEY_RECORDS, JSON.stringify(this.records));
  }
}
