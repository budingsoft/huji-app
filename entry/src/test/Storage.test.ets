import { describe, it, expect } from '@ohos/hypium';
import { HuJiUtils } from '../main/ets/common/Utils';

interface DemoUser {
  name: string;
  age: number;
}

export default function storageUnitTest() {
  describe('UtilsAndJson', () => {
    it('should_safe_parse_valid_json', 0, () => {
      const r = HuJiUtils.safeJson<DemoUser>('{"name":"a","age":1}', { name: '', age: 0 });
      expect(r.name).assertEqual('a');
      expect(r.age).assertEqual(1);
    });

    it('should_safe_parse_invalid_returns_fallback', 0, () => {
      const r = HuJiUtils.safeJson<DemoUser>('not json', { name: 'fb', age: 9 });
      expect(r.name).assertEqual('fb');
      expect(r.age).assertEqual(9);
    });

    it('should_safe_parse_null_returns_fallback', 0, () => {
      const r = HuJiUtils.safeJson<DemoUser>(null, { name: 'fb', age: 9 });
      expect(r.name).assertEqual('fb');
    });
  });
}
