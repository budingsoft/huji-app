/** 养壶打卡记录 */
export class PotRecord {
  id: string = '';
  potId: string = '';
  imagePath: string = '';
  note: string = '';
  tea: string = '';
  mood: string = '';
  createdAt: number = 0;

  static fromJson(s: string): PotRecord {
    const o = JSON.parse(s) as PotRecord;
    return PotRecord.assign(o);
  }

  static assign(o: PotRecord): PotRecord {
    const r = new PotRecord();
    r.id = o.id ?? '';
    r.potId = o.potId ?? '';
    r.imagePath = o.imagePath ?? '';
    r.note = o.note ?? '';
    r.tea = o.tea ?? '';
    r.mood = o.mood ?? '';
    r.createdAt = o.createdAt ?? Date.now();
    return r;
  }
}
