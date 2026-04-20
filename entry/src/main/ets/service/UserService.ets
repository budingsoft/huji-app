import { common } from '@kit.AbilityKit';
import { UserProfile } from '../model/User';
import { HuJiStorage } from './Storage';
import { HuJiConst } from '../common/Constants';
import { HuJiUtils } from '../common/Utils';
import { PotRepository } from './PotRepository';
import { RecordRepository } from './RecordRepository';

/** 用户/会员/统计服务 */
export class UserService {
  private static instance: UserService | null = null;
  private user: UserProfile = UserProfile.defaults();
  private inited: boolean = false;

  static getInstance(): UserService {
    if (!UserService.instance) {
      UserService.instance = new UserService();
    }
    return UserService.instance;
  }

  async init(ctx: common.UIAbilityContext | common.Context): Promise<void> {
    if (this.inited) return;
    await HuJiStorage.getInstance().init(ctx);
    const raw = HuJiStorage.getInstance().getString(HuJiConst.KEY_USER, '');
    if (raw) {
      this.user = UserProfile.assign(HuJiUtils.safeJson<UserProfile>(raw, UserProfile.defaults()));
    } else {
      this.user = UserProfile.defaults();
      await this.save();
    }
    this.inited = true;
  }

  get(): UserProfile {
    return this.user;
  }

  refreshStats(): UserProfile {
    this.user.totalPots = PotRepository.getInstance().count();
    this.user.totalRecords = RecordRepository.getInstance().countAll();
    const streak = RecordRepository.getInstance().computeStreak();
    this.user.streakDays = streak;
    if (streak > this.user.longestStreak) this.user.longestStreak = streak;
    return this.user;
  }

  async update(u: UserProfile): Promise<void> {
    this.user = u;
    await this.save();
  }

  // ============ 会员核心方法 ============

  /** 开通正式会员(durationDays = -1 为终身) */
  async openVip(plan: string, durationDays: number): Promise<void> {
    this.user.isVip = true;
    this.user.vipPlan = plan;
    if (durationDays < 0) {
      this.user.vipExpireAt = 0; // 0 = 永久
    } else {
      // 续期:从现有到期日累加,而不是从今天
      const base = Math.max(this.user.vipExpireAt, Date.now());
      this.user.vipExpireAt = base + durationDays * 86400000;
    }
    await this.save();
  }

  /** 启动 7 天免费试用(只能用一次) */
  async startTrial(): Promise<boolean> {
    if (this.user.trialUsed) return false;
    this.user.trialUsed = true;
    this.user.trialExpireAt = Date.now() + 7 * 86400000;
    this.user.vipPlan = 'trial';
    await this.save();
    return true;
  }

  /** 是否当前为 VIP(包含正式 VIP 与试用期) */
  isVip(): boolean {
    // 终身会员
    if (this.user.isVip && this.user.vipExpireAt === 0 && this.user.vipPlan === 'lifetime') {
      return true;
    }
    // 正式会员未到期
    if (this.user.isVip && this.user.vipExpireAt > Date.now()) {
      return true;
    }
    // 试用期内
    if (this.user.trialExpireAt > Date.now()) {
      return true;
    }
    // 已到期 → 自动清除 isVip 标记
    if (this.user.isVip && this.user.vipExpireAt > 0 && this.user.vipExpireAt <= Date.now()) {
      this.user.isVip = false;
    }
    return false;
  }

  /** 是否在试用期 */
  isInTrial(): boolean {
    return this.user.trialExpireAt > Date.now();
  }

  /** 是否终身会员 */
  isLifetime(): boolean {
    return this.user.vipPlan === 'lifetime' && this.user.vipExpireAt === 0;
  }

  /** 剩余天数(终身返回 -1,非会员返回 0) */
  vipDaysLeft(): number {
    if (this.isLifetime()) return -1;
    const expire = Math.max(this.user.vipExpireAt, this.user.trialExpireAt);
    if (expire <= Date.now()) return 0;
    return Math.ceil((expire - Date.now()) / 86400000);
  }

  /** 是否即将过期(7 天内) */
  isAboutToExpire(): boolean {
    const days = this.vipDaysLeft();
    return days > 0 && days <= 7;
  }

  /** 兑换码(演示用) */
  async redeem(code: string): Promise<string> {
    const c = code.trim().toUpperCase();
    if (!c) return '请输入兑换码';
    if (this.user.redeemedCodes.indexOf(c) >= 0) return '该兑换码已使用';
    // 内置演示码
    const valid: Map<string, number> = new Map();
    valid.set('HUJI2026', 30);     // 月卡
    valid.set('HUJIVIP', 365);     // 年卡
    valid.set('HUJITRY', 7);       // 7 天体验
    valid.set('HUJIFREE', 365);    // 礼品年卡
    if (!valid.has(c)) return '兑换码无效';
    const days = valid.get(c)!;
    await this.openVip(days >= 365 ? 'year' : 'month', days);
    this.user.redeemedCodes.push(c);
    await this.save();
    return `兑换成功!已为您开通 ${days} 天会员`;
  }

  async save(): Promise<void> {
    await HuJiStorage.getInstance().setString(HuJiConst.KEY_USER, JSON.stringify(this.user));
  }
}
