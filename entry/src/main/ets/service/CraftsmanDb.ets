import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'HuJi.CraftsmanDb';
const DOMAIN = 0x0003;

/**
 * 工艺师 SQLite 持久化层
 *
 * 表结构:
 *   craftsmen(id, name, slug, specialties, top_level)
 *   titles(id, craftsman_id, title, short, level, granter, official, year)
 *
 * 首次启动从 rawfile/craftsmen.json 种子化(8000+ 条)
 * 后续可通过远程 JSON 增量更新(预留)
 */

const DB_CONFIG: relationalStore.StoreConfig = {
  name: 'huji_craftsman_v2.db',
  securityLevel: relationalStore.SecurityLevel.S1,
  encrypt: false
};

const SQL_CREATE_CRAFTSMEN = `
CREATE TABLE IF NOT EXISTS craftsmen (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  slug TEXT,
  specialties TEXT,
  top_level INTEGER DEFAULT 0,
  birth INTEGER DEFAULT 0,
  death INTEGER DEFAULT 0,
  gender TEXT DEFAULT '',
  birth_date TEXT DEFAULT ''
)`;

const SQL_CREATE_TITLES = `
CREATE TABLE IF NOT EXISTS titles (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  craftsman_id INTEGER NOT NULL,
  title TEXT NOT NULL,
  short TEXT,
  level INTEGER NOT NULL,
  granter TEXT,
  official INTEGER DEFAULT 1,
  year INTEGER DEFAULT 0
)`;

const SQL_INDEX_NAME = `CREATE INDEX IF NOT EXISTS idx_name ON craftsmen(name)`;
const SQL_INDEX_LEVEL = `CREATE INDEX IF NOT EXISTS idx_top_level ON craftsmen(top_level)`;
const SQL_INDEX_TITLE_CID = `CREATE INDEX IF NOT EXISTS idx_titles_cid ON titles(craftsman_id)`;

interface RawTitle {
  level: number;
  title: string;
  granter: string;
  official: boolean;
  year: number;
}

interface RawCraftsman {
  name: string;
  slug: string;
  specialties: string[];
  titles: RawTitle[];
  birth?: number;
  death?: number;
  gender?: string;
  birth_date?: string;
}

interface RawFileSchema {
  craftsmen: RawCraftsman[];
}

export interface DbCraftsman {
  id: number;
  name: string;
  slug: string;
  specialties: string[];
  topLevel: number;
  birth: number;
  death: number;
  gender: string;
  birthDate: string;
  titles: DbTitle[];
}

export interface DbTitle {
  title: string;
  short: string;
  level: number;
  granter: string;
  official: boolean;
  year: number;
}

export class CraftsmanDb {
  private static store: relationalStore.RdbStore | null = null;
  private static inited: boolean = false;

  static async init(ctx: common.UIAbilityContext | common.Context): Promise<void> {
    if (CraftsmanDb.inited) return;
    try {
      CraftsmanDb.store = await relationalStore.getRdbStore(ctx, DB_CONFIG);
      await CraftsmanDb.store.executeSql(SQL_CREATE_CRAFTSMEN);
      await CraftsmanDb.store.executeSql(SQL_CREATE_TITLES);
      await CraftsmanDb.store.executeSql(SQL_INDEX_NAME);
      await CraftsmanDb.store.executeSql(SQL_INDEX_LEVEL);
      await CraftsmanDb.store.executeSql(SQL_INDEX_TITLE_CID);

      const cnt = await CraftsmanDb.count();
      hilog.info(DOMAIN, TAG, 'craftsmen count: ' + cnt);
      if (cnt === 0) {
        hilog.info(DOMAIN, TAG, 'seeding from rawfile...');
        await CraftsmanDb.seedFromRawfile(ctx);
        const cnt2 = await CraftsmanDb.count();
        hilog.info(DOMAIN, TAG, 'seeded: ' + cnt2);
      }
      CraftsmanDb.inited = true;
    } catch (e) {
      const err = e as Error;
      hilog.error(DOMAIN, TAG, 'init err: ' + err.message);
    }
  }

  /** 从 rawfile/craftsmen.json 种子化 */
  private static async seedFromRawfile(ctx: common.UIAbilityContext | common.Context): Promise<void> {
    if (!CraftsmanDb.store) return;
    const value = await ctx.resourceManager.getRawFileContent('craftsmen.json');
    const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
    const text = decoder.decodeToString(value);
    const parsed = JSON.parse(text) as RawFileSchema;
    const raw: RawCraftsman[] = parsed.craftsmen ?? [];

    await CraftsmanDb.store.beginTransaction();
    try {
      for (const r of raw) {
        const topLevel = r.titles.length > 0 ? Math.max(...r.titles.map(t => t.level)) : 0;
        const cv: relationalStore.ValuesBucket = {
          'name': r.name,
          'slug': r.slug || '',
          'specialties': JSON.stringify(r.specialties || []),
          'top_level': topLevel,
          'birth': r.birth ?? 0,
          'death': r.death ?? 0,
          'gender': r.gender ?? '',
          'birth_date': r.birth_date ?? ''
        };
        const cid = await CraftsmanDb.store.insert('craftsmen', cv);
        for (const t of r.titles) {
          const tv: relationalStore.ValuesBucket = {
            'craftsman_id': cid,
            'title': t.title,
            'short': CraftsmanDb.shortOf(t.level),
            'level': t.level,
            'granter': t.granter,
            'official': t.official ? 1 : 0,
            'year': t.year || 0
          };
          await CraftsmanDb.store.insert('titles', tv);
        }
      }
      await CraftsmanDb.store.commit();
    } catch (e) {
      await CraftsmanDb.store.rollBack();
      throw e as Error;
    }
  }

  private static shortOf(level: number): string {
    switch (level) {
      case 9: return '国大师';
      case 8: return '陶艺大师';
      case 7: return '省大师';
      case 6: return '省名人';
      case 5: return '研高';
      case 4: return '高工';
      case 3: return '中工';
      case 2: return '助工';
      case 1: return '员级';
      default: return '';
    }
  }

  static async count(): Promise<number> {
    if (!CraftsmanDb.store) return 0;
    const rs = await CraftsmanDb.store.querySql('SELECT COUNT(*) AS c FROM craftsmen');
    let n = 0;
    if (rs.goToFirstRow()) {
      n = rs.getLong(rs.getColumnIndex('c'));
    }
    rs.close();
    return n;
  }

  /** 总数统计 */
  static async statsByLevel(): Promise<Map<number, number>> {
    const m: Map<number, number> = new Map();
    if (!CraftsmanDb.store) return m;
    const rs = await CraftsmanDb.store.querySql('SELECT top_level, COUNT(*) AS c FROM craftsmen GROUP BY top_level');
    while (rs.goToNextRow()) {
      const lv = rs.getLong(rs.getColumnIndex('top_level'));
      const c = rs.getLong(rs.getColumnIndex('c'));
      m.set(lv, c);
    }
    rs.close();
    return m;
  }

  /**
   * 按姓名/精确职称等级搜索
   * level=0 表示不限,>0 表示"必须持有该等级的职称"(基于 titles 表 EXISTS)
   */
  static async search(keyword: string, level: number, limit: number): Promise<DbCraftsman[]> {
    if (!CraftsmanDb.store) return [];
    let sql = 'SELECT c.* FROM craftsmen c WHERE 1=1';
    const args: relationalStore.ValueType[] = [];
    if (keyword) {
      sql += ' AND c.name LIKE ?';
      args.push('%' + keyword + '%');
    }
    if (level > 0) {
      sql += ' AND EXISTS (SELECT 1 FROM titles t WHERE t.craftsman_id = c.id AND t.level = ?)';
      args.push(level);
    }
    sql += ' ORDER BY c.top_level DESC, c.name ASC LIMIT ?';
    args.push(limit);

    const rs = await CraftsmanDb.store.querySql(sql, args);
    const list: DbCraftsman[] = [];
    while (rs.goToNextRow()) {
      list.push(CraftsmanDb.rowToCraftsman(rs));
    }
    rs.close();
    return list;
  }

  /** 按 ID 查询单条 + 完整 titles */
  static async findById(id: number): Promise<DbCraftsman | null> {
    if (!CraftsmanDb.store) return null;
    const rs = await CraftsmanDb.store.querySql('SELECT * FROM craftsmen WHERE id = ?', [id]);
    let c: DbCraftsman | null = null;
    if (rs.goToFirstRow()) {
      c = CraftsmanDb.rowToCraftsman(rs);
    }
    rs.close();
    if (c !== null) {
      c.titles = await CraftsmanDb.findTitles(c.id);
    }
    return c;
  }

  /** 按姓名精确查找 */
  static async findByName(name: string): Promise<DbCraftsman | null> {
    if (!CraftsmanDb.store) return null;
    const rs = await CraftsmanDb.store.querySql('SELECT * FROM craftsmen WHERE name = ? LIMIT 1', [name]);
    let c: DbCraftsman | null = null;
    if (rs.goToFirstRow()) {
      c = CraftsmanDb.rowToCraftsman(rs);
    }
    rs.close();
    if (c !== null) {
      c.titles = await CraftsmanDb.findTitles(c.id);
    }
    return c;
  }

  private static async findTitles(cid: number): Promise<DbTitle[]> {
    if (!CraftsmanDb.store) return [];
    const rs = await CraftsmanDb.store.querySql('SELECT * FROM titles WHERE craftsman_id = ? ORDER BY level DESC', [cid]);
    const list: DbTitle[] = [];
    while (rs.goToNextRow()) {
      list.push({
        title: rs.getString(rs.getColumnIndex('title')),
        short: rs.getString(rs.getColumnIndex('short')),
        level: rs.getLong(rs.getColumnIndex('level')),
        granter: rs.getString(rs.getColumnIndex('granter')),
        official: rs.getLong(rs.getColumnIndex('official')) === 1,
        year: rs.getLong(rs.getColumnIndex('year'))
      });
    }
    rs.close();
    return list;
  }

  private static rowToCraftsman(rs: relationalStore.ResultSet): DbCraftsman {
    let specs: string[] = [];
    try {
      const s = rs.getString(rs.getColumnIndex('specialties'));
      if (s) specs = JSON.parse(s) as string[];
    } catch (_) {}
    let gender = '';
    let birthDate = '';
    try { gender = rs.getString(rs.getColumnIndex('gender')); } catch (_) {}
    try { birthDate = rs.getString(rs.getColumnIndex('birth_date')); } catch (_) {}
    return {
      id: rs.getLong(rs.getColumnIndex('id')),
      name: rs.getString(rs.getColumnIndex('name')),
      slug: rs.getString(rs.getColumnIndex('slug')),
      specialties: specs,
      topLevel: rs.getLong(rs.getColumnIndex('top_level')),
      birth: rs.getLong(rs.getColumnIndex('birth')),
      death: rs.getLong(rs.getColumnIndex('death')),
      gender: gender,
      birthDate: birthDate,
      titles: []
    };
  }

  /** 清空数据(用于强制重新种子化或更新) */
  static async clear(): Promise<void> {
    if (!CraftsmanDb.store) return;
    await CraftsmanDb.store.executeSql('DELETE FROM titles');
    await CraftsmanDb.store.executeSql('DELETE FROM craftsmen');
    await CraftsmanDb.store.executeSql('DELETE FROM sqlite_sequence WHERE name=\'craftsmen\' OR name=\'titles\'');
  }
}
