/** 知识条目 */
export class KnowledgeItem {
  id: string = '';
  title: string = '';
  category: string = '';
  summary: string = '';
  content: string = '';
  tag: string = '';

  constructor(id: string, title: string, category: string, summary: string, content: string, tag: string = '') {
    this.id = id;
    this.title = title;
    this.category = category;
    this.summary = summary;
    this.content = content;
    this.tag = tag;
  }
}

/** 器型 */
export class ShapeItem {
  name: string = '';
  alias: string = '';
  era: string = '';
  desc: string = '';
  feature: string = '';
  pairTea: string = '';

  constructor(name: string, alias: string, era: string, desc: string, feature: string, pairTea: string) {
    this.name = name;
    this.alias = alias;
    this.era = era;
    this.desc = desc;
    this.feature = feature;
    this.pairTea = pairTea;
  }
}

/** 泥料 */
export class ClayItem {
  name: string = '';
  origin: string = '';
  color: string = '';
  texture: string = '';
  desc: string = '';
  pairTea: string = '';

  constructor(name: string, origin: string, color: string, texture: string, desc: string, pairTea: string) {
    this.name = name;
    this.origin = origin;
    this.color = color;
    this.texture = texture;
    this.desc = desc;
    this.pairTea = pairTea;
  }
}
