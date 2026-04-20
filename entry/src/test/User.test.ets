import { describe, it, expect } from '@ohos/hypium';
import { UserProfile } from '../main/ets/model/User';

export default function userUnitTest() {
  describe('UserProfileModel', () => {
    it('should_create_default_user', 0, () => {
      const u = UserProfile.defaults();
      expect(u.nickname).assertEqual('茶友');
      expect(u.isVip).assertFalse();
      expect(u.totalPots).assertEqual(0);
      expect(u.streakDays).assertEqual(0);
    });

    it('should_assign_with_partial', 0, () => {
      const o = new UserProfile();
      o.nickname = '茶痴';
      o.totalPots = 5;
      o.streakDays = 12;
      const u = UserProfile.assign(o);
      expect(u.nickname).assertEqual('茶痴');
      expect(u.totalPots).assertEqual(5);
      expect(u.streakDays).assertEqual(12);
      expect(u.longestStreak).assertEqual(0);
    });
  });
}
