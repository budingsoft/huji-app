import { common } from '@kit.AbilityKit';
import { Craftsman, Title, TitleLevel, TitleGranter } from '../model/Craftsman';
import { CraftsmanDb, DbCraftsman, DbTitle } from './CraftsmanDb';

/**
 * 工艺师数据访问门面
 *
 * 数据流:
 *   1. EntryAbility.onCreate → CraftsmanData.init(ctx)
 *   2. init → CraftsmanDb.init(ctx) → 首次启动从 rawfile/craftsmen.json 种子化
 *   3. 页面调用 search() / findByName() → 异步查 SQLite
 *
 * 数据来源: 整理自 taohuren.com 公开名录(2026-04 同步)
 * 总规模: 8176 位工艺师 / 9 级职称
 *
 * 权威核验请前往「宜兴工艺美术(紫砂)专业技术职称查询系统」。
 */

export class CraftsmanData {
  private static featuredMap: Map<string, Craftsman> | null = null;
  private static totalCount: number = 0;

  static async init(ctx: common.UIAbilityContext | common.Context): Promise<void> {
    await CraftsmanDb.init(ctx);
    CraftsmanData.totalCount = await CraftsmanDb.count();
    CraftsmanData.featuredMap = CraftsmanData.buildFeaturedMap();
  }

  static count(): number {
    return CraftsmanData.totalCount;
  }

  /** 异步搜索 — 列表页用 */
  static async search(keyword: string, minLevel: TitleLevel = TitleLevel.UNKNOWN, limit: number = 200): Promise<Craftsman[]> {
    const rows = await CraftsmanDb.search(keyword, minLevel, limit);
    return rows.map(r => CraftsmanData.fromDb(r));
  }

  /** 按姓名查询(详情页用) */
  static async findByName(name: string): Promise<Craftsman | null> {
    // 优先精选数据(有完整 bio)
    const f = CraftsmanData.featured(name);
    if (f) {
      // 同时拉 DB 中的 titles 合并(因为精选数据 titles 可能不全)
      const db = await CraftsmanDb.findByName(name);
      if (db) {
        const merged = CraftsmanData.mergeFeaturedAndDb(f, db);
        return merged;
      }
      return f;
    }
    const db = await CraftsmanDb.findByName(name);
    if (!db) return null;
    return CraftsmanData.fromDb(db);
  }

  static async findById(id: string): Promise<Craftsman | null> {
    // 数字 id → DB
    const n = parseInt(id);
    if (!isNaN(n)) {
      const db = await CraftsmanDb.findById(n);
      if (db) return CraftsmanData.fromDb(db);
    }
    // 字符串 id → 精选 map
    if (CraftsmanData.featuredMap) {
      for (const c of CraftsmanData.featuredMap.values()) {
        if (c.id === id) return c;
      }
    }
    return null;
  }

  /** 各级别人数统计 */
  static async stats(): Promise<Map<number, number>> {
    return await CraftsmanDb.statsByLevel();
  }

  // ============ 转换 / 合并 ============

  private static fromDb(r: DbCraftsman): Craftsman {
    const c = new Craftsman('db_' + r.id, r.name);
    c.birthYear = r.birth || 0;
    c.deathYear = r.death || 0;
    c.birthDate = r.birthDate || '';
    c.gender = r.gender || '';
    c.hometown = '宜兴';
    c.shapes = r.specialties || [];
    if (r.titles && r.titles.length > 0) {
      c.titles = r.titles.map(t => CraftsmanData.dbTitle(t));
    } else if (r.topLevel > 0) {
      // 列表查询场景:titles 未加载,根据 top_level 合成最高职称用于显示
      c.titles = [CraftsmanData.synthTitle(r.topLevel)];
    } else {
      c.titles = [];
    }
    return c;
  }

  private static synthTitle(level: number): Title {
    const name = CraftsmanData.titleNameOf(level);
    const short = CraftsmanData.titleShortOf(level);
    return new Title(name, short, level as TitleLevel, 0, TitleGranter.STATE, true);
  }

  private static titleNameOf(level: number): string {
    switch (level) {
      case 9: return '中国工艺美术大师';
      case 8: return '中国陶瓷艺术大师';
      case 7: return '江苏省工艺美术大师';
      case 6: return '江苏省工艺美术名人';
      case 5: return '研究员级高级工艺美术师';
      case 4: return '高级工艺美术师';
      case 3: return '工艺美术师';
      case 2: return '助理工艺美术师';
      case 1: return '工艺美术员';
      default: return '未评级';
    }
  }

  private static titleShortOf(level: number): string {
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

  private static dbTitle(t: DbTitle): Title {
    let granter = TitleGranter.STATE;
    if (t.granter === 'assoc') granter = TitleGranter.ASSOC;
    else if (t.granter === 'local') granter = TitleGranter.LOCAL;
    else if (t.granter === 'fake') granter = TitleGranter.FAKE;
    return new Title(t.title, t.short, t.level as TitleLevel, t.year, granter, t.official);
  }

  private static featured(name: string): Craftsman | null {
    if (!CraftsmanData.featuredMap) return null;
    return CraftsmanData.featuredMap.get(name) ?? null;
  }

  private static mergeFeaturedAndDb(f: Craftsman, db: DbCraftsman): Craftsman {
    // 用 db 的 titles(更全),保留 featured 的 bio/师承/成就/擅长
    const merged = new Craftsman(f.id, f.name);
    merged.gender = f.gender;
    merged.birthYear = f.birthYear || db.birth || 0;
    merged.deathYear = f.deathYear || db.death || 0;
    merged.hometown = f.hometown;
    merged.master = f.master;
    merged.shapes = f.shapes.length > 0 ? f.shapes : db.specialties;
    merged.clays = f.clays;
    merged.bio = f.bio;
    merged.achievements = f.achievements;
    merged.isVerified = f.isVerified;
    merged.warning = f.warning;
    // titles 取最长的那一组
    const dbTitles = db.titles.map(t => CraftsmanData.dbTitle(t));
    merged.titles = dbTitles.length >= f.titles.length ? dbTitles : f.titles;
    return merged;
  }

  // ============ 精选 13 位详细数据 ============

  private static buildFeaturedMap(): Map<string, Craftsman> {
    const m: Map<string, Craftsman> = new Map();
    const list: Craftsman[] = [
      CraftsmanData.guJingzhou(),
      CraftsmanData.jiangRong(),
      CraftsmanData.xuHantang(),
      CraftsmanData.wangYinxian(),
      CraftsmanData.guShaopei(),
      CraftsmanData.baoZhiqiang(),
      CraftsmanData.heDaohong(),
      CraftsmanData.zhouGuizhen(),
      CraftsmanData.jiYishun(),
      CraftsmanData.geJun()
    ];
    for (const c of list) m.set(c.name, c);
    return m;
  }

  private static guJingzhou(): Craftsman {
    const c = new Craftsman('gjz', '顾景舟');
    c.gender = '男'; c.birthYear = 1915; c.deathYear = 1996;
    c.master = '储铭';
    c.shapes = ['石瓢', '提璧', '掇球', '汉云'];
    c.clays = ['原矿紫泥', '底槽清'];
    c.bio = '紫砂泰斗,被誉为「壶艺泰斗」「一代宗师」。早年学艺于储铭,后博采众长,自成一家。其作品以严谨的造型、精湛的工艺和深厚的文化内涵著称。';
    c.achievements = ['1988 年获评首批中国工艺美术大师', '代表作《提璧组壶》《雪华壶》《石瓢壶》', '《宜兴紫砂珍赏》主编'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 1988, TitleGranter.STATE, true)
    ];
    return c;
  }

  private static jiangRong(): Craftsman {
    const c = new Craftsman('jr', '蒋蓉');
    c.gender = '女'; c.birthYear = 1919; c.deathYear = 2008;
    c.master = '伯父蒋鸿泉';
    c.shapes = ['花器', '荷花壶', '南瓜壶', '青蛙壶'];
    c.clays = ['朱泥', '段泥', '紫泥'];
    c.bio = '中国工艺美术大师,紫砂花器一代宗师。其作品造型逼真、色彩艳丽,擅于将自然形态融入紫砂创作。';
    c.achievements = ['1993 年获评中国工艺美术大师', '代表作《荷花壶》《南瓜壶》《佛手壶》'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 1993, TitleGranter.STATE, true)
    ];
    return c;
  }

  private static xuHantang(): Craftsman {
    const c = new Craftsman('xht', '徐汉棠');
    c.gender = '男'; c.birthYear = 1932;
    c.master = '顾景舟';
    c.shapes = ['仿古', '掇球', '石瓢', '上新桥'];
    c.clays = ['底槽清', '原矿紫泥'];
    c.bio = '顾景舟首席弟子,中国工艺美术大师。其作品继承师傅严谨细腻的工艺,又有自己的创新与发展。';
    c.achievements = ['1997 年获评中国工艺美术大师', '中国紫砂界承上启下的代表人物'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 1997, TitleGranter.STATE, true)
    ];
    return c;
  }

  private static wangYinxian(): Craftsman {
    const c = new Craftsman('wyx', '汪寅仙');
    c.gender = '女'; c.birthYear = 1943; c.deathYear = 2018;
    c.master = '吴云根、朱可心';
    c.shapes = ['花器', '光器', '曲壶'];
    c.clays = ['原矿紫泥', '段泥'];
    c.bio = '中国工艺美术大师,紫砂花器领军人物。师从吴云根和朱可心,集众家之长,作品端庄大方。';
    c.achievements = ['1993 年获评中国工艺美术大师', '代表作《曲壶》《圣思桃杯》'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 1993, TitleGranter.STATE, true)
    ];
    return c;
  }

  private static guShaopei(): Craftsman {
    const c = new Craftsman('gsp', '顾绍培');
    c.gender = '男'; c.birthYear = 1945;
    c.master = '陈福渊';
    c.shapes = ['大型壶', '高风亮节', '百寿瓶'];
    c.clays = ['原矿紫泥', '底槽清'];
    c.bio = '中国工艺美术大师,擅长大型壶艺创作。';
    c.achievements = ['2006 年获评中国工艺美术大师', '代表作《高风亮节壶》《百寿瓶》'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 2006, TitleGranter.STATE, true)
    ];
    return c;
  }

  private static baoZhiqiang(): Craftsman {
    const c = new Craftsman('bzq', '鲍志强');
    c.gender = '男'; c.birthYear = 1946;
    c.master = '吴云根';
    c.shapes = ['陶刻', '光器', '文人壶'];
    c.clays = ['原矿紫泥', '段泥'];
    c.bio = '中国工艺美术大师,陶刻艺术与制壶兼修,文人风骨突出。';
    c.achievements = ['2006 年获评中国工艺美术大师', '陶刻名家'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 2006, TitleGranter.STATE, true)
    ];
    return c;
  }

  private static heDaohong(): Craftsman {
    const c = new Craftsman('hdh', '何道洪');
    c.gender = '男'; c.birthYear = 1943;
    c.master = '王寅春、裴石民';
    c.shapes = ['筋纹器', '光素器', '何氏风格'];
    c.clays = ['底槽清'];
    c.bio = '中国陶瓷艺术大师,自创「何氏风格」,壶身饱满有力,极富张力。';
    c.achievements = ['代表作《大集玉壶》《松鼠葡萄壶》', '何氏风格创立者'];
    c.titles = [
      new Title('中国陶瓷艺术大师', '陶艺大师', TitleLevel.CHINA_CERAMIC_MASTER, 2003, TitleGranter.ASSOC, true)
    ];
    return c;
  }

  private static zhouGuizhen(): Craftsman {
    const c = new Craftsman('zgz', '周桂珍');
    c.gender = '女'; c.birthYear = 1943;
    c.master = '王寅春、顾景舟';
    c.shapes = ['光器', '提梁壶', '集玉壶'];
    c.clays = ['原矿紫泥', '底槽清'];
    c.bio = '中国工艺美术大师,光器名家,工艺精严,造型端庄。';
    c.achievements = ['2006 年获评中国工艺美术大师', '代表作《集玉壶》《追月提梁》'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 2006, TitleGranter.STATE, true)
    ];
    return c;
  }

  private static jiYishun(): Craftsman {
    const c = new Craftsman('jys', '季益顺');
    c.gender = '男'; c.birthYear = 1960;
    c.master = '王小龙';
    c.shapes = ['花器', '光花结合', '季氏风格'];
    c.clays = ['原矿紫泥', '段泥'];
    c.bio = '中国工艺美术大师,擅花器与光器结合。';
    c.achievements = ['2018 年获评中国工艺美术大师'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 2018, TitleGranter.STATE, true)
    ];
    return c;
  }

  private static geJun(): Craftsman {
    const c = new Craftsman('gj', '葛军');
    c.gender = '男'; c.birthYear = 1963;
    c.shapes = ['创新壶', '色釉装饰'];
    c.clays = ['原矿紫泥'];
    c.bio = '中国工艺美术大师,擅长紫砂与色釉结合,作品风格鲜明。';
    c.achievements = ['创新派代表'];
    c.titles = [
      new Title('中国工艺美术大师', '国大师', TitleLevel.CHINA_MASTER, 2018, TitleGranter.STATE, true)
    ];
    return c;
  }
}
