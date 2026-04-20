import { describe, it, expect } from '@ohos/hypium';
import { HuJiUtils } from '../main/ets/common/Utils';

export default function utilsUnitTest() {
  describe('HuJiUtils', () => {
    it('uuid_should_be_unique', 0, () => {
      const a = HuJiUtils.uuid();
      const b = HuJiUtils.uuid();
      expect(a).not().assertEqual(b);
      expect(a.length > 10).assertTrue();
    });

    it('formatDate_returns_yyyy_mm_dd', 0, () => {
      const ts = new Date(2026, 3, 7).getTime();
      const s = HuJiUtils.formatDate(ts);
      expect(s).assertEqual('2026-04-07');
    });

    it('formatDateDot_returns_yyyy_mm_dd', 0, () => {
      const ts = new Date(2026, 3, 7).getTime();
      const s = HuJiUtils.formatDateDot(ts);
      expect(s).assertEqual('2026.04.07');
    });

    it('formatTime_returns_HH_mm', 0, () => {
      const d = new Date();
      d.setHours(9, 30, 0, 0);
      const s = HuJiUtils.formatTime(d.getTime());
      expect(s).assertEqual('09:30');
    });

    it('relativeTime_just_now', 0, () => {
      expect(HuJiUtils.relativeTime(Date.now() - 1000)).assertEqual('刚刚');
    });

    it('relativeTime_minutes', 0, () => {
      const r = HuJiUtils.relativeTime(Date.now() - 5 * 60000);
      expect(r.indexOf('分钟前') >= 0).assertTrue();
    });

    it('relativeTime_hours', 0, () => {
      const r = HuJiUtils.relativeTime(Date.now() - 3 * 3600000);
      expect(r.indexOf('小时前') >= 0).assertTrue();
    });

    it('relativeTime_days', 0, () => {
      const r = HuJiUtils.relativeTime(Date.now() - 5 * 86400000);
      expect(r.indexOf('天前') >= 0).assertTrue();
    });

    it('daysBetween_should_be_correct', 0, () => {
      const d1 = new Date(2026, 3, 1).getTime();
      const d2 = new Date(2026, 3, 7).getTime();
      expect(HuJiUtils.daysBetween(d1, d2)).assertEqual(6);
    });

    it('isSameDay_should_be_true_for_same_day', 0, () => {
      const d1 = new Date(2026, 3, 7, 8).getTime();
      const d2 = new Date(2026, 3, 7, 23).getTime();
      expect(HuJiUtils.isSameDay(d1, d2)).assertTrue();
    });

    it('isSameDay_should_be_false_for_different_day', 0, () => {
      const d1 = new Date(2026, 3, 6).getTime();
      const d2 = new Date(2026, 3, 7).getTime();
      expect(HuJiUtils.isSameDay(d1, d2)).assertFalse();
    });

    it('fmtNum_should_add_thousands_separator', 0, () => {
      expect(HuJiUtils.fmtNum(1234567)).assertEqual('1,234,567');
      expect(HuJiUtils.fmtNum(100)).assertEqual('100');
    });
  });
}
