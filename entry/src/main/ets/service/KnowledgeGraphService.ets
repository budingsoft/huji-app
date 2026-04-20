import { relationalStore } from '@kit.ArkData';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';

/** 师承关系节点 */
export interface LineageNode {
  name: string;
  master: string;
  maxTitleLevel: number;
  apprenticeCount: number;
}

/** 树形节点（师承树用） */
export interface TreeNode {
  name: string;
  level: number;         // 职称等级
  childCount: number;    // 徒弟数
  depth: number;         // 在树中的深度
  expanded: boolean;
  children: TreeNode[];
}

/** 师承边 */
export interface LineageEdge {
  master: string;
  apprentice: string;
}

/** 工艺师详情（含师承） */
export interface CraftsmanDetail {
  name: string;
  gender: string;
  birthYear: number;
  hometown: string;
  era: string;
  master: string;         // 主师父（兼容旧字段）
  masters: string[];      // 所有师父列表（来自 lineage 反查）
  maxTitleLevel: number;
  titles: string[];
  apprentices: string[];
  works: string[];
}

/** 器型信息 */
export interface ShapeInfo {
  name: string;
  fullName: string;
  category: string;
  description: string;
  features: string;
  suitableTea: string;
}

/** 泥料信息 */
export interface ClayInfo {
  name: string;
  category: string;
  color: string;
  mine: string;
  description: string;
  suitableTea: string;
}

/**
 * 知识图谱查询服务（单例）
 * 从 rawfile/knowledge.db 读取 SQLite 数据
 */
export class KnowledgeGraphService {
  private static instance: KnowledgeGraphService | null = null;
  private store: relationalStore.RdbStore | null = null;
  private inited: boolean = false;

  static getInstance(): KnowledgeGraphService {
    if (!KnowledgeGraphService.instance) {
      KnowledgeGraphService.instance = new KnowledgeGraphService();
    }
    return KnowledgeGraphService.instance;
  }

  // 版本号：更新 db 内容或 schema 时必须递增
  private static readonly DB_VERSION = 5;

  /** 紫砂七老 —— 永远排在名师榜最前 */
  private static readonly SEVEN_OLD_MASTERS: string[] = [
    '顾景舟', '任淦庭', '吴云根', '朱可心', '裴石民', '王寅春', '蒋蓉'
  ];

  async init(context: common.UIAbilityContext | common.Context): Promise<void> {
    if (this.inited) return;
    try {
      const dbDir = `${context.databaseDir}/rdb`;
      const dbPath = `${dbDir}/knowledge.db`;
      const versionFile = `${dbDir}/knowledge.version`;

      try { fs.mkdirSync(dbDir, true); } catch (_) {}

      // 对比版本号决定是否重新复制
      let needCopy = true;
      try {
        if (fs.accessSync(versionFile)) {
          const vFile = fs.openSync(versionFile, fs.OpenMode.READ_ONLY);
          const buf = new ArrayBuffer(16);
          const bytes = fs.readSync(vFile.fd, buf);
          fs.closeSync(vFile);
          const decoder = new util.TextDecoder('utf-8');
          const stored = parseInt(decoder.decodeToString(new Uint8Array(buf.slice(0, bytes))), 10);
          if (stored === KnowledgeGraphService.DB_VERSION) {
            needCopy = false;
          } else {
            console.info(`KnowledgeGraphService: version mismatch, stored=${stored} current=${KnowledgeGraphService.DB_VERSION}`);
          }
        }
      } catch (_) {
        needCopy = true;
      }

      if (needCopy) {
        console.info('KnowledgeGraphService: copying knowledge.db from rawfile');
        // 先关闭可能已打开的旧库
        if (this.store) {
          try { await this.store.close(); } catch (_) {}
          this.store = null;
        }
        try { fs.unlinkSync(dbPath); } catch (_) {}
        try { fs.unlinkSync(`${dbPath}-wal`); } catch (_) {}
        try { fs.unlinkSync(`${dbPath}-shm`); } catch (_) {}

        const rawData = context.resourceManager.getRawFileContentSync('knowledge.db');
        const file = fs.openSync(dbPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
        fs.writeSync(file.fd, rawData.buffer);
        fs.closeSync(file);

        // 写入版本号
        const vf = fs.openSync(versionFile, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
        fs.writeSync(vf.fd, String(KnowledgeGraphService.DB_VERSION));
        fs.closeSync(vf);
      }

      // 打开数据库（此时已有数据）
      const config: relationalStore.StoreConfig = {
        name: 'knowledge.db',
        securityLevel: relationalStore.SecurityLevel.S1,
      };
      this.store = await relationalStore.getRdbStore(context, config);

      // 验证表是否存在
      try {
        const test = await this.store.querySql('SELECT COUNT(*) FROM craftsman');
        if (test.goToFirstRow()) {
          const cnt = test.getLong(0);
          console.info(`KnowledgeGraphService: craftsman count = ${cnt}`);
        }
        test.close();
      } catch (e) {
        console.error('KnowledgeGraphService: table check failed', JSON.stringify(e));
      }

      this.inited = true;
      console.info('KnowledgeGraphService: initialized successfully');
    } catch (e) {
      console.error('KnowledgeGraphService init error:', JSON.stringify(e));
    }
  }

  // ============ 师承查询 ============

  /** 获取某人的师承链（向上追溯，优先用 lineage 表反查最高等级师父） */
  async getLineageUp(name: string): Promise<string[]> {
    if (!this.store) return [];
    const chain: string[] = [name];
    let current = name;
    for (let i = 0; i < 10; i++) {
      // 优先从 lineage 反查（按师父等级降序取第一个）
      const result = await this.store.querySql(`
        SELECT l.master as name
        FROM lineage l
        LEFT JOIN craftsman c ON l.master = c.name
        WHERE l.apprentice = ?
        ORDER BY COALESCE(c.max_title_level, 0) DESC
        LIMIT 1
      `, [current]);
      let master = '';
      if (result.goToFirstRow()) {
        master = result.getString(result.getColumnIndex('name'));
      }
      result.close();

      // 兜底：从 craftsman.master 字段取
      if (!master) {
        const r2 = await this.store.querySql(
          'SELECT master FROM craftsman WHERE name = ? AND master != ""', [current]
        );
        if (r2.goToFirstRow()) {
          master = r2.getString(r2.getColumnIndex('master'));
        }
        r2.close();
      }

      if (master && !chain.includes(master)) {
        chain.unshift(master);
        current = master;
      } else {
        break;
      }
    }
    return chain;
  }

  /** 获取某人的徒弟列表（按徒弟的职称等级降序，再按徒弟的徒弟数降序） */
  async getApprentices(masterName: string): Promise<string[]> {
    if (!this.store) return [];
    const result = await this.store.querySql(`
      SELECT l.apprentice as name
      FROM lineage l
      LEFT JOIN craftsman c ON l.apprentice = c.name
      WHERE l.master = ?
      ORDER BY COALESCE(c.max_title_level, 0) DESC,
               (SELECT COUNT(*) FROM lineage WHERE master = l.apprentice) DESC,
               l.apprentice
    `, [masterName]);
    const list: string[] = [];
    while (result.goToNextRow()) {
      list.push(result.getString(result.getColumnIndex('name')));
    }
    result.close();
    return list;
  }

  /** 构建师承树（指定根节点，展开一层徒弟） */
  async buildTree(rootName: string, depth: number = 0): Promise<TreeNode> {
    const apprentices = await this.getApprentices(rootName);
    let level = 0;
    if (this.store) {
      const r = await this.store.querySql(
        'SELECT max_title_level FROM craftsman WHERE name = ?', [rootName]
      );
      if (r.goToFirstRow()) {
        level = r.getLong(r.getColumnIndex('max_title_level'));
      }
      r.close();
    }
    const children: TreeNode[] = [];
    for (const a of apprentices) {
      let childLevel = 0;
      let grandChildCount = 0;
      if (this.store) {
        const r = await this.store.querySql(
          'SELECT max_title_level FROM craftsman WHERE name = ?', [a]
        );
        if (r.goToFirstRow()) {
          childLevel = r.getLong(r.getColumnIndex('max_title_level'));
        }
        r.close();
        const r2 = await this.store.querySql(
          'SELECT COUNT(*) as cnt FROM lineage WHERE master = ?', [a]
        );
        if (r2.goToFirstRow()) {
          grandChildCount = r2.getLong(r2.getColumnIndex('cnt'));
        }
        r2.close();
      }
      children.push({
        name: a,
        level: childLevel,
        childCount: grandChildCount,
        depth: depth + 1,
        expanded: false,
        children: [],
      });
    }
    return {
      name: rootName,
      level: level,
      childCount: apprentices.length,
      depth: depth,
      expanded: true,
      children: children,
    };
  }

  /** 获取顶级工艺师（紫砂七老置顶，其余按职称等级+徒弟数降序） */
  async getTopMasters(limit: number = 10): Promise<LineageNode[]> {
    if (!this.store) return [];
    const list: LineageNode[] = [];
    const addedNames = new Set<string>();

    // 1. 紫砂七老置顶（按固定顺序）
    for (const name of KnowledgeGraphService.SEVEN_OLD_MASTERS) {
      const r = await this.store.querySql(`
        SELECT c.name as name,
               c.max_title_level as level,
               (SELECT COUNT(*) FROM lineage WHERE master = c.name) as cnt
        FROM craftsman c WHERE c.name = ?
      `, [name]);
      if (r.goToFirstRow()) {
        list.push({
          name: r.getString(r.getColumnIndex('name')),
          master: '',
          maxTitleLevel: r.getLong(r.getColumnIndex('level')),
          apprenticeCount: r.getLong(r.getColumnIndex('cnt')),
        });
        addedNames.add(name);
      }
      r.close();
    }

    // 2. 其他 Level 7+ 有徒弟的大师（排除七老）
    const remaining = limit - list.length;
    if (remaining > 0) {
      const result = await this.store.querySql(`
        SELECT c.name as name,
               c.max_title_level as level,
               (SELECT COUNT(*) FROM lineage WHERE master = c.name) as cnt
        FROM craftsman c
        WHERE c.max_title_level >= 7
          AND EXISTS (SELECT 1 FROM lineage WHERE master = c.name)
        ORDER BY c.max_title_level DESC, cnt DESC
        LIMIT ?
      `, [(limit + 10).toString()]);

      while (result.goToNextRow() && list.length < limit) {
        const name = result.getString(result.getColumnIndex('name'));
        if (addedNames.has(name)) continue;
        list.push({
          name: name,
          master: '',
          maxTitleLevel: result.getLong(result.getColumnIndex('level')),
          apprenticeCount: result.getLong(result.getColumnIndex('cnt')),
        });
        addedNames.add(name);
      }
      result.close();
    }

    return list;
  }

  // ============ 工艺师详情 ============

  async getCraftsmanDetail(name: string): Promise<CraftsmanDetail | null> {
    if (!this.store) return null;

    const r = await this.store.querySql(
      'SELECT * FROM craftsman WHERE name = ?', [name]
    );
    if (!r.goToFirstRow()) {
      r.close();
      return null;
    }

    const detail: CraftsmanDetail = {
      name: r.getString(r.getColumnIndex('name')),
      gender: r.getString(r.getColumnIndex('gender')),
      birthYear: r.getLong(r.getColumnIndex('birth_year')),
      hometown: r.getString(r.getColumnIndex('hometown')),
      era: r.getString(r.getColumnIndex('era')),
      master: r.getString(r.getColumnIndex('master')),
      masters: [],
      maxTitleLevel: r.getLong(r.getColumnIndex('max_title_level')),
      titles: [],
      apprentices: [],
      works: [],
    };
    r.close();

    // 从 lineage 表反查所有师父（按师父职称等级降序）
    const mr = await this.store.querySql(`
      SELECT l.master as name
      FROM lineage l
      LEFT JOIN craftsman c ON l.master = c.name
      WHERE l.apprentice = ?
      ORDER BY COALESCE(c.max_title_level, 0) DESC, l.master
    `, [name]);
    while (mr.goToNextRow()) {
      detail.masters.push(mr.getString(mr.getColumnIndex('name')));
    }
    mr.close();

    // 如果 lineage 里没查到，用 craftsman.master 字段兜底
    if (detail.masters.length === 0 && detail.master) {
      detail.masters = [detail.master];
    }
    // 主师父取 masters 列表第一个（等级最高的）
    if (detail.masters.length > 0) {
      detail.master = detail.masters[0];
    }

    // 职称
    const tr = await this.store.querySql(
      'SELECT title FROM craftsman_title WHERE craftsman_name = ? ORDER BY level DESC', [name]
    );
    while (tr.goToNextRow()) {
      detail.titles.push(tr.getString(tr.getColumnIndex('title')));
    }
    tr.close();

    // 徒弟
    detail.apprentices = await this.getApprentices(name);

    // 代表作
    const wr = await this.store.querySql(
      'SELECT name FROM work WHERE craftsman_name = ?', [name]
    );
    while (wr.goToNextRow()) {
      detail.works.push(wr.getString(wr.getColumnIndex('name')));
    }
    wr.close();

    return detail;
  }

  // ============ 搜索 ============

  async searchCraftsman(keyword: string, limit: number = 20): Promise<string[]> {
    if (!this.store) return [];
    const result = await this.store.querySql(
      'SELECT name FROM craftsman WHERE name LIKE ? ORDER BY max_title_level DESC LIMIT ?',
      [`%${keyword}%`, limit.toString()]
    );
    const list: string[] = [];
    while (result.goToNextRow()) {
      list.push(result.getString(result.getColumnIndex('name')));
    }
    result.close();
    return list;
  }

  // ============ 器型/泥料 ============

  async getAllShapes(): Promise<ShapeInfo[]> {
    if (!this.store) return [];
    const result = await this.store.querySql('SELECT * FROM shape ORDER BY name');
    const list: ShapeInfo[] = [];
    while (result.goToNextRow()) {
      list.push({
        name: result.getString(result.getColumnIndex('name')),
        fullName: result.getString(result.getColumnIndex('full_name')),
        category: result.getString(result.getColumnIndex('category')),
        description: result.getString(result.getColumnIndex('description')),
        features: result.getString(result.getColumnIndex('features')),
        suitableTea: result.getString(result.getColumnIndex('suitable_tea')),
      });
    }
    result.close();
    return list;
  }

  async getAllClays(): Promise<ClayInfo[]> {
    if (!this.store) return [];
    const result = await this.store.querySql('SELECT * FROM clay ORDER BY name');
    const list: ClayInfo[] = [];
    while (result.goToNextRow()) {
      list.push({
        name: result.getString(result.getColumnIndex('name')),
        category: result.getString(result.getColumnIndex('category')),
        color: result.getString(result.getColumnIndex('color')),
        mine: result.getString(result.getColumnIndex('mine')),
        description: result.getString(result.getColumnIndex('description')),
        suitableTea: result.getString(result.getColumnIndex('suitable_tea')),
      });
    }
    result.close();
    return list;
  }

  // ============ 统计 ============

  async getStats(): Promise<Record<string, number>> {
    if (!this.store) return {};
    const tables = ['craftsman', 'lineage', 'work', 'shape', 'clay'];
    const stats: Record<string, number> = {};
    for (const t of tables) {
      const r = await this.store.querySql(`SELECT COUNT(*) as cnt FROM ${t}`);
      if (r.goToFirstRow()) {
        stats[t] = r.getLong(r.getColumnIndex('cnt'));
      }
      r.close();
    }
    return stats;
  }
}
