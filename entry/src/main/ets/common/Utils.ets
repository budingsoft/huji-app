/** 工具函数 */
export class HuJiUtils {
  /** 生成 UUID(简化版) */
  static uuid(): string {
    const r = (): string => Math.floor((1 + Math.random()) * 0x10000).toString(16).substring(1);
    return `${r()}${r()}-${r()}-${r()}-${r()}-${r()}${r()}${r()}`;
  }

  /** 时间戳格式化 yyyy-MM-dd */
  static formatDate(ts: number): string {
    const d = new Date(ts);
    const y = d.getFullYear();
    const m = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    return `${y}-${m}-${day}`;
  }

  /** 时间戳格式化 yyyy.MM.dd */
  static formatDateDot(ts: number): string {
    const d = new Date(ts);
    const y = d.getFullYear();
    const m = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    return `${y}.${m}.${day}`;
  }

  /** 时间戳格式化 HH:mm */
  static formatTime(ts: number): string {
    const d = new Date(ts);
    const hh = d.getHours().toString().padStart(2, '0');
    const mm = d.getMinutes().toString().padStart(2, '0');
    return `${hh}:${mm}`;
  }

  /** 中文友好相对时间 */
  static relativeTime(ts: number): string {
    const now = Date.now();
    const diff = now - ts;
    const m = Math.floor(diff / 60000);
    const h = Math.floor(diff / 3600000);
    const d = Math.floor(diff / 86400000);
    if (m < 1) return '刚刚';
    if (m < 60) return `${m} 分钟前`;
    if (h < 24) return `${h} 小时前`;
    if (d < 30) return `${d} 天前`;
    return HuJiUtils.formatDate(ts);
  }

  /** 计算两个日期相差天数(以日为单位,不含时分) */
  static daysBetween(t1: number, t2: number): number {
    const d1 = new Date(t1);
    d1.setHours(0, 0, 0, 0);
    const d2 = new Date(t2);
    d2.setHours(0, 0, 0, 0);
    return Math.round((d2.getTime() - d1.getTime()) / 86400000);
  }

  /** 判断是否同一天 */
  static isSameDay(t1: number, t2: number): boolean {
    return HuJiUtils.daysBetween(t1, t2) === 0;
  }

  /** 数字千分位 */
  static fmtNum(n: number): string {
    return n.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  }

  /** 简单 JSON safe parse */
  static safeJson<T>(s: string | null | undefined, fallback: T): T {
    if (!s) return fallback;
    try {
      return JSON.parse(s) as T;
    } catch (_) {
      return fallback;
    }
  }
}
