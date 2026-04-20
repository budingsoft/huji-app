import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { HuJiConst } from '../common/Constants';

/**
 * Preferences 封装
 * 提供同步内存缓存 + 异步持久化
 */
export class HuJiStorage {
  private static instance: HuJiStorage | null = null;
  private pref: preferences.Preferences | null = null;
  private cache: Map<string, string> = new Map();
  private inited: boolean = false;

  static getInstance(): HuJiStorage {
    if (!HuJiStorage.instance) {
      HuJiStorage.instance = new HuJiStorage();
    }
    return HuJiStorage.instance;
  }

  async init(ctx: common.UIAbilityContext | common.Context): Promise<void> {
    if (this.inited) return;
    try {
      this.pref = await preferences.getPreferences(ctx, HuJiConst.PREF_NAME);
      // 预热 keys 到 cache
      const keys: string[] = [
        HuJiConst.KEY_USER, HuJiConst.KEY_POTS, HuJiConst.KEY_RECORDS,
        HuJiConst.KEY_THEME, HuJiConst.KEY_REMIND_TIME,
        HuJiConst.KEY_FIRST_LAUNCH, HuJiConst.KEY_CURRENT_POT_ID
      ];
      for (const k of keys) {
        const v = await this.pref.get(k, '') as string;
        if (v) this.cache.set(k, v);
      }
      this.inited = true;
    } catch (e) {
      console.error('HuJiStorage init err', JSON.stringify(e));
    }
  }

  getString(key: string, def: string = ''): string {
    return this.cache.get(key) ?? def;
  }

  async setString(key: string, value: string): Promise<void> {
    this.cache.set(key, value);
    if (this.pref) {
      await this.pref.put(key, value);
      await this.pref.flush();
    }
  }

  getBool(key: string, def: boolean = false): boolean {
    const v = this.cache.get(key);
    if (v === undefined) return def;
    return v === '1' || v === 'true';
  }

  async setBool(key: string, value: boolean): Promise<void> {
    await this.setString(key, value ? '1' : '0');
  }

  getNumber(key: string, def: number = 0): number {
    const v = this.cache.get(key);
    if (v === undefined) return def;
    const n = Number(v);
    return Number.isNaN(n) ? def : n;
  }

  async setNumber(key: string, value: number): Promise<void> {
    await this.setString(key, value.toString());
  }

  async remove(key: string): Promise<void> {
    this.cache.delete(key);
    if (this.pref) {
      await this.pref.delete(key);
      await this.pref.flush();
    }
  }

  async clear(): Promise<void> {
    this.cache.clear();
    if (this.pref) {
      await this.pref.clear();
      await this.pref.flush();
    }
  }
}
