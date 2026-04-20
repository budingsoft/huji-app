import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { HuJiStorage } from './Storage';

const KEY_REMIND_ENABLED = 'remind_enabled';
const KEY_REMIND_HOUR = 'remind_hour';
const KEY_REMIND_ID = 'remind_agent_id';

/**
 * 每日打卡提醒服务
 * 基于 reminderAgentManager（后台代理提醒），应用不在前台也能触发通知
 */
export class ReminderService {
  private static instance: ReminderService | null = null;

  static getInstance(): ReminderService {
    if (!ReminderService.instance) {
      ReminderService.instance = new ReminderService();
    }
    return ReminderService.instance;
  }

  /** 请求通知权限 */
  async requestPermission(): Promise<boolean> {
    try {
      const granted = await notificationManager.isNotificationEnabled();
      if (granted) return true;
      await notificationManager.requestEnableNotification();
      return true;
    } catch (_) {
      return false;
    }
  }

  /** 根据当前设置刷新提醒（开关变化 / 时间变化时调用） */
  async refresh(): Promise<void> {
    // 先取消旧的
    await this.cancel();

    const enabled = HuJiStorage.getInstance().getBool(KEY_REMIND_ENABLED, true);
    if (!enabled) return;

    const hour = HuJiStorage.getInstance().getNumber(KEY_REMIND_HOUR, 8);
    await this.schedule(hour);
  }

  /** 设置每日提醒 */
  private async schedule(hour: number): Promise<void> {
    try {
      const hasPermission = await this.requestPermission();
      if (!hasPermission) return;

      const reminder: reminderAgentManager.ReminderRequestAlarm = {
        reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_ALARM,
        hour: hour,
        minute: 0,
        daysOfWeek: [1, 2, 3, 4, 5, 6, 7], // 每天
        title: '壶记 · 养壶提醒',
        content: '今天给爱壶泡一道茶吧，持续养护包浆更润。',
        ringDuration: 5,
        snoozeTimes: 0,
        wantAgent: {
          pkgName: 'com.budinginfo.huji',
          abilityName: 'EntryAbility',
        },
        actionButton: [
          { title: '去打卡', type: reminderAgentManager.ActionButtonType.ACTION_BUTTON_TYPE_CLOSE },
        ],
      };

      const reminderId = await reminderAgentManager.publishReminder(reminder);
      await HuJiStorage.getInstance().setNumber(KEY_REMIND_ID, reminderId);
    } catch (e) {
      console.error('ReminderService.schedule error:', JSON.stringify(e));
    }
  }

  /** 取消已设置的提醒 */
  private async cancel(): Promise<void> {
    try {
      const oldId = HuJiStorage.getInstance().getNumber(KEY_REMIND_ID, -1);
      if (oldId >= 0) {
        await reminderAgentManager.cancelReminder(oldId);
        await HuJiStorage.getInstance().remove(KEY_REMIND_ID);
      }
    } catch (_) {
      // 可能已被系统清理，忽略
    }
  }
}
