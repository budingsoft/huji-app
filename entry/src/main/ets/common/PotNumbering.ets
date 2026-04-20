import { Pot } from '../model/Pot';
import { HuJiUtils } from './Utils';

/**
 * 壶编号生成工具
 * - 入库编号：HJ-YYMMDD-NN（当日序号）
 * - 壶籍码：HJ·XXXXXX（指纹前 6 位，装饰性）
 */
export class PotNumbering {
  /**
   * 生成入库编号:HJ-YYMMDD-NN
   *
   * 关键规则(修过一次 bug):
   * 只数已经有同日前缀编号的壶。不能用 createdAt 做兜底计数,
   * 因为那会把"当前正在生成编号的那把壶自己"和"其他没编号的壶"
   * 都误算进来,导致序号从 04/05 起跳。
   */
  static genRegistrationNumber(allPots: Pot[]): string {
    const now = new Date();
    const y = now.getFullYear() % 100;
    const m = now.getMonth() + 1;
    const d = now.getDate();
    const dateStr = `${y.toString().padStart(2, '0')}${m.toString().padStart(2, '0')}${d.toString().padStart(2, '0')}`;
    const prefix = `HJ-${dateStr}-`;

    // 找出今日已有编号的最大序号(忽略无号的壶)
    let maxSeq = 0;
    for (const p of allPots) {
      if (!p.registrationNumber || !p.registrationNumber.startsWith(prefix)) continue;
      const suffix = p.registrationNumber.substring(prefix.length);
      const n = parseInt(suffix, 10);
      if (!isNaN(n) && n > maxSeq) maxSeq = n;
    }
    const seq = (maxSeq + 1).toString().padStart(2, '0');
    return `${prefix}${seq}`;
  }

  /**
   * 一次性修复存量数据里的重复/缺失编号
   * 按 createdAt 升序给所有壶重新分配同日前缀的序号
   * 只触及有冲突的,没冲突的保持原样
   *
   * 返回重新编号的壶数
   */
  static renumberDuplicates(allPots: Pot[]): number {
    // 按注册号分组,找出重复
    const regMap = new Map<string, Pot[]>();
    const noReg: Pot[] = [];
    for (const p of allPots) {
      if (!p.registrationNumber) {
        noReg.push(p);
        continue;
      }
      if (!regMap.has(p.registrationNumber)) regMap.set(p.registrationNumber, []);
      regMap.get(p.registrationNumber)!.push(p);
    }

    // 找出每个重复组里 createdAt 最早的那把保持原号,其余的标记为待重编
    const needRenumber: Pot[] = [];
    for (const group of regMap.values()) {
      if (group.length <= 1) continue;
      group.sort((a, b) => a.createdAt - b.createdAt);
      for (let i = 1; i < group.length; i++) needRenumber.push(group[i]);
    }
    for (const p of noReg) needRenumber.push(p);

    if (needRenumber.length === 0) return 0;

    // 按 createdAt 升序处理,每次算下一个可用序号
    needRenumber.sort((a, b) => a.createdAt - b.createdAt);
    for (const p of needRenumber) {
      // 把这把壶的号清空,让 genRegistrationNumber 看不到它
      const oldReg = p.registrationNumber;
      p.registrationNumber = '';
      // 用 p 自己的 createdAt 作为"今日"的日期参考
      p.registrationNumber = PotNumbering.genForDate(allPots, p.createdAt);
      if (p.registrationNumber === oldReg) {
        // 极端情况:没法分配新号,回滚
        p.registrationNumber = oldReg;
      }
    }
    return needRenumber.length;
  }

  /** 给指定时间戳生成编号(renumberDuplicates 用) */
  private static genForDate(allPots: Pot[], ts: number): string {
    const now = new Date(ts);
    const y = now.getFullYear() % 100;
    const m = now.getMonth() + 1;
    const d = now.getDate();
    const dateStr = `${y.toString().padStart(2, '0')}${m.toString().padStart(2, '0')}${d.toString().padStart(2, '0')}`;
    const prefix = `HJ-${dateStr}-`;
    let maxSeq = 0;
    for (const p of allPots) {
      if (!p.registrationNumber || !p.registrationNumber.startsWith(prefix)) continue;
      const suffix = p.registrationNumber.substring(prefix.length);
      const n = parseInt(suffix, 10);
      if (!isNaN(n) && n > maxSeq) maxSeq = n;
    }
    const seq = (maxSeq + 1).toString().padStart(2, '0');
    return `${prefix}${seq}`;
  }

  /** 从指纹派生壶籍码：取前 6 位，中间加点分隔 */
  static genRegistryCode(fingerprint: string): string {
    if (!fingerprint || fingerprint.length < 6) return '';
    const part1 = fingerprint.substring(0, 3);
    const part2 = fingerprint.substring(3, 6);
    return `${part1}·${part2}`.toUpperCase();
  }
}
