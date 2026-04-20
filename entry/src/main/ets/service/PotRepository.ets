import { common } from '@kit.AbilityKit';
import { Pot } from '../model/Pot';
import { HuJiStorage } from './Storage';
import { HuJiConst } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';
import { PotNumbering } from '../common/PotNumbering';

/**
 * 紫砂壶数据仓库(单例)
 * 全部内存 + Preferences JSON 持久化
 */
export class PotRepository {
  private static instance: PotRepository | null = null;
  private pots: Pot[] = [];
  private inited: boolean = false;

  static getInstance(): PotRepository {
    if (!PotRepository.instance) {
      PotRepository.instance = new PotRepository();
    }
    return PotRepository.instance;
  }

  async init(ctx: common.UIAbilityContext | common.Context): Promise<void> {
    if (this.inited) return;
    await HuJiStorage.getInstance().init(ctx);
    const raw = HuJiStorage.getInstance().getString(HuJiConst.KEY_POTS, '[]');
    this.pots = HuJiUtils.safeJson<Pot[]>(raw, []).map(p => Pot.assign(p));
    // 首次启动时,如果空,植入 demo 数据
    if (this.pots.length === 0 && !HuJiStorage.getInstance().getBool(HuJiConst.KEY_FIRST_LAUNCH, false)) {
      await this.seedDemo();
      await HuJiStorage.getInstance().setBool(HuJiConst.KEY_FIRST_LAUNCH, true);
    }
    // 自动修复存量数据里的重复/缺失入库编号
    // 老数据(在 PotNumbering bug 期间创建的)可能出现多把壶共用同一个 HJ-YYMMDD-NN
    const fixed = PotNumbering.renumberDuplicates(this.pots);
    if (fixed > 0) {
      console.info(`PotRepository: renumbered ${fixed} duplicate/missing registration numbers`);
      await this.save();
    }
    this.inited = true;
  }

  private async seedDemo(): Promise<void> {
    const demos: Pot[] = [
      this.makeDemo('西施 · 拙朴', '陈韵', '西施', '原矿底槽清', 220),
      this.makeDemo('石瓢 · 听雨', '王砚', '石瓢', '老段泥', 180),
      this.makeDemo('仿古 · 清欢', '李墨', '仿古', '降坡泥', 200)
    ];
    for (const d of demos) {
      this.pots.push(d);
    }
    await this.save();
  }

  private makeDemo(name: string, author: string, shape: string, clay: string, ml: number): Pot {
    const p = Pot.create(name);
    p.id = HuJiUtils.uuid();
    p.author = author;
    p.shape = shape;
    p.clay = clay;
    p.capacityMl = ml;
    p.purchaseDate = Date.now() - 86400000 * 60;
    p.purchasePrice = 1880;
    p.source = '宜兴丁蜀镇';
    p.note = '初心之作,慢慢养。';
    p.coverPath = '';
    return p;
  }

  /** 列出所有壶,置顶在前,然后按 updatedAt 降序 */
  list(): Pot[] {
    return this.pots.slice().sort((a, b) => {
      if (a.pinned !== b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt - a.updatedAt;
    });
  }

  count(): number {
    return this.pots.length;
  }

  findById(id: string): Pot | null {
    return this.pots.find(p => p.id === id) ?? null;
  }

  async add(pot: Pot): Promise<Pot> {
    if (!pot.id) pot.id = HuJiUtils.uuid();
    if (!pot.createdAt) pot.createdAt = Date.now();
    pot.updatedAt = Date.now();
    this.pots.push(pot);
    await this.save();
    return pot;
  }

  async update(pot: Pot): Promise<void> {
    pot.updatedAt = Date.now();
    const i = this.pots.findIndex(p => p.id === pot.id);
    if (i >= 0) {
      this.pots[i] = pot;
      await this.save();
    }
  }

  async remove(id: string): Promise<void> {
    this.pots = this.pots.filter(p => p.id !== id);
    await this.save();
  }

  async togglePin(id: string): Promise<void> {
    const p = this.findById(id);
    if (p) {
      p.pinned = !p.pinned;
      p.updatedAt = Date.now();
      await this.save();
    }
  }

  private async save(): Promise<void> {
    await HuJiStorage.getInstance().setString(HuJiConst.KEY_POTS, JSON.stringify(this.pots));
  }
}
