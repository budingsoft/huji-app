/**
 * 壶的多角度照片
 * 一把壶可以有多张照片，每张标注角度和指纹
 */
export class PotPhoto {
  id: string = '';
  path: string = '';          // 沙箱内文件路径
  angle: string = 'other';    // 角度：front/seal/top/side/back/detail/other
  label: string = '';         // 用户自定义说明
  fingerprint: string = '';   // 这张照片的 dHash
  isCover: boolean = false;   // 是否当前封面
  createdAt: number = 0;

  static create(path: string, angle: string): PotPhoto {
    const p = new PotPhoto();
    p.id = PotPhoto.genId();
    p.path = path;
    p.angle = angle;
    p.createdAt = Date.now();
    return p;
  }

  static assign(o: PotPhoto): PotPhoto {
    const p = new PotPhoto();
    p.id = o.id ?? PotPhoto.genId();
    p.path = o.path ?? '';
    p.angle = o.angle ?? 'other';
    p.label = o.label ?? '';
    p.fingerprint = o.fingerprint ?? '';
    p.isCover = o.isCover ?? false;
    p.createdAt = o.createdAt ?? Date.now();
    return p;
  }

  private static genId(): string {
    return 'ph_' + Date.now().toString(36) + Math.random().toString(36).substring(2, 8);
  }
}

/** 角度定义 */
export class PotPhotoAngle {
  key: string;
  label: string;
  desc: string;
  required: boolean;

  constructor(key: string, label: string, desc: string, required: boolean) {
    this.key = key;
    this.label = label;
    this.desc = desc;
    this.required = required;
  }
}

/** 角度枚举及对应的中文标签 */
export const POT_PHOTO_ANGLES: PotPhotoAngle[] = [
  new PotPhotoAngle('front', '正面全景', '展示整体造型', false),
  new PotPhotoAngle('seal', '底款特写', '生成壶指纹的关键', true),
  new PotPhotoAngle('top', '俯视图', '壶盖与口沿', false),
  new PotPhotoAngle('side', '侧面 45°', '壶嘴与壶把', false),
  new PotPhotoAngle('detail', '细节特写', '泥料/窑变/独特之处', false),
];

/** 根据 angle key 获取中文标签 */
export function angleLabel(angle: string): string {
  for (const a of POT_PHOTO_ANGLES) {
    if (a.key === angle) return a.label;
  }
  return '其他';
}
