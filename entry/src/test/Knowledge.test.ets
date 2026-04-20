import { describe, it, expect } from '@ohos/hypium';
import { KnowledgeData } from '../main/ets/service/KnowledgeData';

export default function knowledgeUnitTest() {
  describe('KnowledgeData', () => {
    it('should_have_at_least_8_knowledge_items', 0, () => {
      const list = KnowledgeData.knowledge();
      expect(list.length >= 8).assertTrue();
    });

    it('every_knowledge_should_have_id_and_content', 0, () => {
      const list = KnowledgeData.knowledge();
      for (const k of list) {
        expect(k.id.length > 0).assertTrue();
        expect(k.title.length > 0).assertTrue();
        expect(k.content.length > 0).assertTrue();
      }
    });

    it('should_have_at_least_12_shapes', 0, () => {
      const list = KnowledgeData.shapes();
      expect(list.length >= 12).assertTrue();
    });

    it('every_shape_should_have_required_fields', 0, () => {
      const list = KnowledgeData.shapes();
      for (const s of list) {
        expect(s.name.length > 0).assertTrue();
        expect(s.desc.length > 0).assertTrue();
        expect(s.feature.length > 0).assertTrue();
        expect(s.pairTea.length > 0).assertTrue();
      }
    });

    it('should_have_at_least_10_clays', 0, () => {
      const list = KnowledgeData.clays();
      expect(list.length >= 10).assertTrue();
    });

    it('every_clay_should_have_pair_tea', 0, () => {
      const list = KnowledgeData.clays();
      for (const c of list) {
        expect(c.pairTea.length > 0).assertTrue();
        expect(c.origin.length > 0).assertTrue();
      }
    });
  });
}
