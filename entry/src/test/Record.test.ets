import { describe, it, expect } from '@ohos/hypium';
import { PotRecord } from '../main/ets/model/Record';

export default function recordUnitTest() {
  describe('PotRecordModel', () => {
    it('should_assign_with_defaults', 0, () => {
      const r = PotRecord.assign(new PotRecord());
      expect(r.id).assertEqual('');
      expect(r.note).assertEqual('');
      expect(r.tea).assertEqual('');
      expect(r.mood).assertEqual('');
      expect(r.createdAt > 0).assertTrue();
    });

    it('should_serialize_round_trip', 0, () => {
      const r = new PotRecord();
      r.id = 'rec-1';
      r.potId = 'pot-1';
      r.note = '今日泡了一道老白茶';
      r.tea = '白茶';
      r.mood = '惬意';
      r.createdAt = 1700000000000;
      const json = JSON.stringify(r);
      const restored = PotRecord.fromJson(json);
      expect(restored.id).assertEqual('rec-1');
      expect(restored.potId).assertEqual('pot-1');
      expect(restored.tea).assertEqual('白茶');
      expect(restored.mood).assertEqual('惬意');
      expect(restored.createdAt).assertEqual(1700000000000);
    });
  });
}
