/**
 * 紫砂工艺师职称体系
 *
 * 国家/省级正规职称(劳动人事部门认定):
 *   - 中国工艺美术大师 (国家级,最高,人社部)
 *   - 中国陶瓷艺术大师 (国家级,中国轻工业联合会)
 *   - 江苏省工艺美术大师 (省级)
 *   - 江苏省工艺美术名人 (省级)
 *   - 研究员级高级工艺美术师 (研高,正高级)
 *   - 高级工艺美术师 (高工,副高级)
 *   - 工艺美术师 (中级)
 *   - 助理工艺美术师 (初级)
 *   - 工艺美术员 (员级)
 *
 * 行业协会"虚衔"(常见售卖,不被官方认可):
 *   - 国际紫砂大师 / 世界陶瓷艺术大师
 *   - 民间艺术家 / 非遗传承人(地方协会颁的需查)
 */
export enum TitleGranter {
  STATE = 'state',           // 国家/省人社、轻工联
  ASSOC = 'assoc',           // 正规行业协会(中陶协等)
  LOCAL = 'local',           // 地方协会
  FAKE = 'fake'              // 野鸡/付费
}

export enum TitleLevel {
  CHINA_MASTER = 9,          // 中国工艺美术大师
  CHINA_CERAMIC_MASTER = 8,  // 中国陶瓷艺术大师
  PROVINCE_MASTER = 7,       // 江苏省工艺美术大师
  PROVINCE_CELEB = 6,        // 江苏省工艺美术名人
  RESEARCH_HIGH = 5,         // 研究员级高级工艺美术师(研高)
  HIGH = 4,                  // 高级工艺美术师(高工)
  MID = 3,                   // 工艺美术师(中工/工艺师)
  ASSIST = 2,                // 助理工艺美术师(助工)
  MEMBER = 1,                // 工艺美术员(员级)
  UNKNOWN = 0
}

export class Title {
  name: string = '';            // 职称全称
  short: string = '';           // 简称
  level: TitleLevel = TitleLevel.UNKNOWN;
  grantYear: number = 0;        // 评定年份
  granter: TitleGranter = TitleGranter.STATE;
  official: boolean = true;     // 是否官方认可

  constructor(name: string, short: string, level: TitleLevel, grantYear: number, granter: TitleGranter = TitleGranter.STATE, official: boolean = true) {
    this.name = name;
    this.short = short;
    this.level = level;
    this.grantYear = grantYear;
    this.granter = granter;
    this.official = official;
  }
}

export class Craftsman {
  id: string = '';
  name: string = '';
  gender: string = '';
  birthYear: number = 0;
  deathYear: number = 0;       // 0 表示在世
  birthDate: string = '';       // yyyy.mm.dd 精确日期
  hometown: string = '宜兴';
  master: string = '';          // 师承
  shapes: string[] = [];        // 擅长器型
  clays: string[] = [];         // 擅长泥料
  bio: string = '';             // 简介
  achievements: string[] = [];  // 代表作/成就
  titles: Title[] = [];         // 历年职称
  isVerified: boolean = true;   // 是否经官方查询系统验证
  warning: string = '';         // 红黑榜警示

  /** 当前最高有效职称 */
  topTitle(): Title | null {
    if (!this.titles || this.titles.length === 0) return null;
    return this.titles.slice().sort((a, b) => b.level - a.level)[0];
  }

  /** 最高职称等级(无返回 UNKNOWN) */
  topLevel(): TitleLevel {
    const t = this.topTitle();
    return t ? t.level : TitleLevel.UNKNOWN;
  }

  /** 最高职称名称(无返回空) */
  topLabel(): string {
    const t = this.topTitle();
    return t ? levelLabelOf(t.level) : '';
  }

  /** 是否有有效职称 */
  hasTitle(): boolean {
    return this.titles.length > 0;
  }

  ageStr(): string {
    if (this.birthYear === 0) return '';
    if (this.deathYear > 0) {
      return `${this.birthYear} - ${this.deathYear}`;
    }
    const age = new Date().getFullYear() - this.birthYear;
    if (this.birthDate) {
      return `${this.birthDate} · ${age} 岁`;
    }
    return `${this.birthYear} 年生 · ${age} 岁`;
  }

  /** 是否有出生信息可显示 */
  hasBirth(): boolean {
    return this.birthYear > 0;
  }

  constructor(id: string, name: string) {
    this.id = id;
    this.name = name;
  }
}

/** 类内引用别名(避免类内调用顶层函数的循环) */
function levelLabelOf(level: TitleLevel): string {
  return levelLabel(level);
}

/** 工具:职称等级文字 */
export function levelLabel(level: TitleLevel): string {
  switch (level) {
    case TitleLevel.CHINA_MASTER: return '中国工艺美术大师';
    case TitleLevel.CHINA_CERAMIC_MASTER: return '中国陶瓷艺术大师';
    case TitleLevel.PROVINCE_MASTER: return '省工艺美术大师';
    case TitleLevel.PROVINCE_CELEB: return '省工艺美术名人';
    case TitleLevel.RESEARCH_HIGH: return '研究员级高工';
    case TitleLevel.HIGH: return '高级工艺美术师';
    case TitleLevel.MID: return '工艺美术师';
    case TitleLevel.ASSIST: return '助理工艺美术师';
    case TitleLevel.MEMBER: return '工艺美术员';
    default: return '未评级';
  }
}

export function levelColor(level: TitleLevel): string {
  if (level >= TitleLevel.CHINA_MASTER) return '#D4AF7A';   // 烫金
  if (level >= TitleLevel.PROVINCE_MASTER) return '#B8743D'; // 紫砂主色
  if (level >= TitleLevel.RESEARCH_HIGH) return '#8C4A2B';
  if (level >= TitleLevel.HIGH) return '#7A6F60';
  if (level >= TitleLevel.MID) return '#7A6F60';
  return '#5A5044';
}

export function granterLabel(g: TitleGranter): string {
  switch (g) {
    case TitleGranter.STATE: return '政府认定';
    case TitleGranter.ASSOC: return '行业协会';
    case TitleGranter.LOCAL: return '地方协会';
    case TitleGranter.FAKE: return '野鸡职称';
  }
}
