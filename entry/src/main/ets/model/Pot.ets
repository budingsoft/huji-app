import { PotPhoto } from './PotPhoto';

/** 单张照片的深度嵌入向量 */
export class PotEmbedding {
  angle: string = '';       // 'front' | 'seal' | 'top' | 'side' | 'detail' | 'other'
  vector: number[] = [];    // L2 归一化后的特征向量(DINOv2 ViT-B CLS+GeM = 1536 维)
  createdAt: number = 0;

  static create(angle: string, vector: number[]): PotEmbedding {
    const e = new PotEmbedding();
    e.angle = angle;
    e.vector = vector.slice();
    e.createdAt = Date.now();
    return e;
  }

  static assign(o: PotEmbedding): PotEmbedding {
    const e = new PotEmbedding();
    e.angle = o.angle ?? '';
    e.vector = Array.isArray(o.vector) ? o.vector.slice() : [];
    e.createdAt = o.createdAt ?? 0;
    return e;
  }
}

/** 紫砂壶模型 */
export class Pot {
  id: string = '';
  name: string = '';
  author: string = '';
  shape: string = '';
  clay: string = '';
  capacityMl: number = 0;
  purchaseDate: number = 0;
  purchasePrice: number = 0;
  source: string = '';
  note: string = '';
  coverPath: string = '';           // 当前封面（冗余字段，便于列表渲染）
  fingerprint: string = '';         // 兼容老字段 - 现转为 primaryFingerprint
  photos: PotPhoto[] = [];          // 多角度照片
  primaryFingerprint: string = '';  // 主指纹(dHash,64 bit,粗筛阶段用)
  embeddings: PotEmbedding[] = [];  // 每个角度一个 DINOv2 嵌入向量(精匹配用)
  registrationNumber: string = '';  // 入库编号 HJ-YYMMDD-NN
  registryCode: string = '';        // 壶籍码（指纹派生，6 字符）
  sealDescriptor: string = '';     // SIFT 颗粒纹理指纹（Base64 序列化）
  pinned: boolean = false;
  createdAt: number = 0;
  updatedAt: number = 0;

  static create(name: string): Pot {
    const p = new Pot();
    p.name = name;
    p.createdAt = Date.now();
    p.updatedAt = p.createdAt;
    return p;
  }

  /** 序列化 */
  toJson(): string {
    return JSON.stringify(this);
  }

  static fromJson(s: string): Pot {
    const o = JSON.parse(s) as Pot;
    return Pot.assign(o);
  }

  static assign(o: Pot): Pot {
    const p = new Pot();
    p.id = o.id ?? '';
    p.name = o.name ?? '';
    p.author = o.author ?? '';
    p.shape = o.shape ?? '';
    p.clay = o.clay ?? '';
    p.capacityMl = o.capacityMl ?? 0;
    p.purchaseDate = o.purchaseDate ?? 0;
    p.purchasePrice = o.purchasePrice ?? 0;
    p.source = o.source ?? '';
    p.note = o.note ?? '';
    p.coverPath = o.coverPath ?? '';
    p.fingerprint = o.fingerprint ?? '';
    // 反序列化 photos 数组
    const rawPhotos: PotPhoto[] = o.photos ?? [];
    p.photos = rawPhotos.map(rp => PotPhoto.assign(rp));
    p.primaryFingerprint = o.primaryFingerprint ?? o.fingerprint ?? '';
    // 反序列化 embeddings 数组(新字段,老数据 JSON 里可能没有)
    const rawEmbs: PotEmbedding[] = o.embeddings ?? [];
    p.embeddings = Array.isArray(rawEmbs) ? rawEmbs.map(re => PotEmbedding.assign(re)) : [];
    p.registrationNumber = o.registrationNumber ?? '';
    p.registryCode = o.registryCode ?? '';
    p.sealDescriptor = o.sealDescriptor ?? '';
    p.pinned = o.pinned ?? false;
    p.createdAt = o.createdAt ?? Date.now();
    p.updatedAt = o.updatedAt ?? p.createdAt;
    return p;
  }
}
