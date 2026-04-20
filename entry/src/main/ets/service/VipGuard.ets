import { router, promptAction } from '@kit.ArkUI';
import { HuJiConst } from '../common/Constants';
import { HuJiColor } from '../common/Theme';
import { UserService } from './UserService';
import { PotRepository } from './PotRepository';
import { RecordRepository } from './RecordRepository';

/**
 * 会员功能守卫
 * 在受限操作前调用,自动判断是否放行 / 弹付费墙
 *
 * ★ 免费推广期：所有功能全部开放，不做任何限制。
 *   上架收费时将 FREE_PROMOTION 改为 false 即可恢复限制。
 */
export class VipGuard {

  /** 免费推广期开关 — true 时所有功能无限制开放 */
  static readonly FREE_PROMOTION: boolean = true;

  /** 检查能否再添加一把壶 */
  static canAddPot(): boolean {
    if (VipGuard.FREE_PROMOTION) return true;
    if (UserService.getInstance().isVip()) return true;
    return PotRepository.getInstance().count() < HuJiConst.FREE_MAX_POTS;
  }

  /** 检查能否给某把壶再添加一条打卡记录 */
  static canAddRecord(potId: string): boolean {
    if (VipGuard.FREE_PROMOTION) return true;
    if (UserService.getInstance().isVip()) return true;
    return RecordRepository.getInstance().countByPot(potId) < HuJiConst.FREE_MAX_RECORDS_PER_POT;
  }

  /** 高级功能(包浆延时/数字证书等) */
  static canUsePremium(): boolean {
    if (VipGuard.FREE_PROMOTION) return true;
    return UserService.getInstance().isVip();
  }

  /** 弹付费墙 — 添加壶超限 */
  static showAddPotPaywall(): void {
    promptAction.showDialog({
      title: '免费版限制',
      message: `免费版最多收藏 ${HuJiConst.FREE_MAX_POTS} 把壶。开通会员可添加无限把,记录每一把的成长。`,
      buttons: [
        { text: '稍后再说', color: HuJiColor.TEXT_SECONDARY },
        { text: '开通会员', color: HuJiColor.BRAND_ACCENT }
      ]
    }).then((r) => {
      if (r.index === 1) {
        router.pushUrl({ url: HuJiConst.ROUTE_MEMBERSHIP });
      }
    }).catch((_e: Error) => {});
  }

  /** 弹付费墙 — 单壶照片超限 */
  static showAddRecordPaywall(): void {
    promptAction.showDialog({
      title: '免费版限制',
      message: `免费版每把壶最多 ${HuJiConst.FREE_MAX_RECORDS_PER_POT} 条养护记录。开通会员可不限次数。`,
      buttons: [
        { text: '稍后再说', color: HuJiColor.TEXT_SECONDARY },
        { text: '开通会员', color: HuJiColor.BRAND_ACCENT }
      ]
    }).then((r) => {
      if (r.index === 1) {
        router.pushUrl({ url: HuJiConst.ROUTE_MEMBERSHIP });
      }
    }).catch((_e: Error) => {});
  }

  /** 弹付费墙 — 高级功能 */
  static showPremiumPaywall(featureName: string): void {
    promptAction.showDialog({
      title: '会员专属功能',
      message: `「${featureName}」是会员专属。开通会员立即解锁。`,
      buttons: [
        { text: '稍后再说', color: HuJiColor.TEXT_SECONDARY },
        { text: '了解会员', color: HuJiColor.BRAND_ACCENT }
      ]
    }).then((r) => {
      if (r.index === 1) {
        router.pushUrl({ url: HuJiConst.ROUTE_MEMBERSHIP });
      }
    }).catch((_e: Error) => {});
  }
}
