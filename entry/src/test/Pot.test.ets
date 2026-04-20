import { describe, it, expect, beforeEach } from '@ohos/hypium';
import { Pot } from '../main/ets/model/Pot';

export default function potUnitTest() {
  describe('PotModel', () => {
    let pot: Pot;
    beforeEach(() => {
      pot = Pot.create('西施 · 拙朴');
    });

    it('should_create_with_name_and_timestamps', 0, () => {
      expect(pot.name).assertEqual('西施 · 拙朴');
      expect(pot.createdAt > 0).assertTrue();
      expect(pot.updatedAt).assertEqual(pot.createdAt);
    });

    it('should_have_default_empty_fields', 0, () => {
      expect(pot.author).assertEqual('');
      expect(pot.shape).assertEqual('');
      expect(pot.clay).assertEqual('');
      expect(pot.capacityMl).assertEqual(0);
      expect(pot.pinned).assertFalse();
    });

    it('should_serialize_and_deserialize', 0, () => {
      pot.id = 'test-id-1';
      pot.shape = '西施';
      pot.clay = '底槽清';
      pot.capacityMl = 220;
      const json = pot.toJson();
      const restored = Pot.fromJson(json);
      expect(restored.id).assertEqual('test-id-1');
      expect(restored.shape).assertEqual('西施');
      expect(restored.clay).assertEqual('底槽清');
      expect(restored.capacityMl).assertEqual(220);
    });

    it('should_assign_safely_with_partial_fields', 0, () => {
      const partial: Pot = new Pot();
      partial.name = 'partial';
      const assigned = Pot.assign(partial);
      expect(assigned.name).assertEqual('partial');
      expect(assigned.author).assertEqual('');
      expect(assigned.createdAt > 0).assertTrue();
    });
  });
}
