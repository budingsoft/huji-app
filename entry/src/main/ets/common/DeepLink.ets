import { PotRepository } from '../service/PotRepository';

/**
 * 壶记 huji:// 深链解析工具
 * 格式：huji://pot/open?reg=HJ-YYMMDD-NN&code=ABCDEF&fp=<16hex>&n=<name>
 *
 * 优先级：入库编号(reg) > 完整指纹(fp) > 壶籍码(code)
 */
export class DeepLink {
  /** 判断是否壶记深链 */
  static isHujiLink(uri: string): boolean {
    return !!uri && uri.startsWith('huji://');
  }

  /** 仅解析 query，返回 k-v 字典（未找到 ? 时返回空对象） */
  static parseQuery(uri: string): Record<string, string> {
    const out: Record<string, string> = {};
    if (!uri) return out;
    const idx = uri.indexOf('?');
    if (idx < 0) return out;
    const parts = uri.substring(idx + 1).split('&');
    for (const p of parts) {
      const eq = p.indexOf('=');
      if (eq > 0) {
        const k = p.substring(0, eq);
        try {
          out[k] = decodeURIComponent(p.substring(eq + 1));
        } catch (_) {
          out[k] = p.substring(eq + 1);
        }
      }
    }
    return out;
  }

  /** 从 huji:// URL 中查找匹配的本地 pot.id，未匹配返回空字符串 */
  static resolvePotId(uri: string): string {
    if (!DeepLink.isHujiLink(uri)) return '';
    const q = DeepLink.parseQuery(uri);
    const pots = PotRepository.getInstance().list();

    const reg = q['reg'];
    if (reg) {
      for (const p of pots) {
        if (p.registrationNumber === reg) return p.id;
      }
    }
    const fp = q['fp'];
    if (fp) {
      for (const p of pots) {
        if ((p.primaryFingerprint || p.fingerprint) === fp) return p.id;
      }
    }
    const code = q['code'];
    if (code) {
      for (const p of pots) {
        if (p.registryCode === code) return p.id;
      }
    }
    return '';
  }
}
