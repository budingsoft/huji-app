/** 用户信息 */
export class UserProfile {
  nickname: string = '茶友';
  avatarPath: string = '';
  isVip: boolean = false;
  vipExpireAt: number = 0;       // 时间戳; 0 表示永久(终身)或未开通
  vipPlan: string = '';          // 'month' / 'year' / 'lifetime' / 'trial'
  trialUsed: boolean = false;    // 是否用过 7 天试用
  trialExpireAt: number = 0;
  redeemedCodes: string[] = [];  // 用过的兑换码
  totalPots: number = 0;
  totalRecords: number = 0;
  streakDays: number = 0;
  longestStreak: number = 0;
  lastCheckInDate: number = 0;
  galleryName: string = '';      // 数字展馆名,如"含翠山房"
  createdAt: number = 0;

  static defaults(): UserProfile {
    const u = new UserProfile();
    u.createdAt = Date.now();
    return u;
  }

  static assign(o: UserProfile): UserProfile {
    const u = new UserProfile();
    u.nickname = o.nickname ?? '茶友';
    u.avatarPath = o.avatarPath ?? '';
    u.isVip = o.isVip ?? false;
    u.vipExpireAt = o.vipExpireAt ?? 0;
    u.vipPlan = o.vipPlan ?? '';
    u.trialUsed = o.trialUsed ?? false;
    u.trialExpireAt = o.trialExpireAt ?? 0;
    u.redeemedCodes = o.redeemedCodes ?? [];
    u.totalPots = o.totalPots ?? 0;
    u.totalRecords = o.totalRecords ?? 0;
    u.streakDays = o.streakDays ?? 0;
    u.longestStreak = o.longestStreak ?? 0;
    u.lastCheckInDate = o.lastCheckInDate ?? 0;
    u.galleryName = o.galleryName ?? '';
    u.createdAt = o.createdAt ?? Date.now();
    return u;
  }
}
