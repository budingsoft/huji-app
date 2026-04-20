import { iap } from '@kit.IAPKit';
import { common } from '@kit.AbilityKit';
import { UserService } from './UserService';

/**
 * IAP 商品 ID（需与 AGC 控制台配置的商品 ID 一致）
 *
 * AGC 控制台配置步骤：
 * 1. 进入 AGC 控制台 → 我的应用 → 壶记
 * 2. 左侧「盈利」→「商品管理」→「添加商品」
 * 3. 创建以下 2 个商品：
 *    - huji_vip_month   (自动续订订阅, ¥12/月)
 *    - huji_vip_year    (自动续订订阅, ¥60/年)
 */
export class IAPProducts {
  static readonly MONTH: string = 'huji_vip_month';
  static readonly YEAR: string = 'huji_vip_year';

  static idOf(planKey: string): string {
    if (planKey === 'month') return IAPProducts.MONTH;
    if (planKey === 'year') return IAPProducts.YEAR;
    return '';
  }

  static typeOf(): iap.ProductType {
    return iap.ProductType.AUTORENEWABLE;
  }
}

/** 查询到的商品信息 */
export interface ProductInfo {
  productId: string;
  planKey: string;
  price: string;
  currency: string;
  productName: string;
}

/** 购买结果 */
export interface PurchaseResult {
  success: boolean;
  message: string;
  planKey?: string;
}

/**
 * 华为 IAP 支付服务（单例）
 */
export class PaymentService {
  private static instance: PaymentService | null = null;
  private context: common.UIAbilityContext | null = null;
  private iapAvailable: boolean = false;
  private cachedProducts: Map<string, ProductInfo> = new Map();

  static getInstance(): PaymentService {
    if (!PaymentService.instance) {
      PaymentService.instance = new PaymentService();
    }
    return PaymentService.instance;
  }

  setContext(ctx: common.UIAbilityContext): void {
    this.context = ctx;
  }

  async checkEnvironment(): Promise<boolean> {
    if (!this.context) return false;
    try {
      await iap.queryEnvironmentStatus(this.context);
      this.iapAvailable = true;
    } catch (_) {
      this.iapAvailable = false;
    }
    return this.iapAvailable;
  }

  isIAPAvailable(): boolean {
    return this.iapAvailable;
  }

  // ===================== 查询商品 =====================

  async queryProducts(): Promise<ProductInfo[]> {
    if (!this.context || !this.iapAvailable) return [];

    const results: ProductInfo[] = [];

    try {
      const param: iap.QueryProductsParameter = {
        productType: iap.ProductType.AUTORENEWABLE,
        productIds: [IAPProducts.MONTH, IAPProducts.YEAR],
      };
      const products: iap.Product[] = await iap.queryProducts(this.context, param);
      for (const p of products) {
        const info: ProductInfo = {
          productId: p.id,
          planKey: this.productIdToPlanKey(p.id),
          price: p.price,
          currency: p.currency,
          productName: p.name,
        };
        results.push(info);
        this.cachedProducts.set(info.planKey, info);
      }
    } catch (e) {
      console.warn('PaymentService: query products failed', JSON.stringify(e));
    }

    return results;
  }

  getProductPrice(planKey: string): string | null {
    return this.cachedProducts.get(planKey)?.price ?? null;
  }

  // ===================== 购买 =====================

  async purchase(planKey: string): Promise<PurchaseResult> {
    if (!this.context) {
      return { success: false, message: '应用上下文未初始化' };
    }

    const productId = IAPProducts.idOf(planKey);
    if (!productId) {
      return { success: false, message: '无效的套餐' };
    }

    if (!this.iapAvailable) {
      return this.demoPurchase(planKey);
    }

    try {
      const purchaseParam: iap.PurchaseParameter = {
        productType: iap.ProductType.AUTORENEWABLE,
        productId: productId,
      };
      await iap.purchase(this.context, purchaseParam);

      await this.activateVip(planKey);

      return {
        success: true,
        message: '购买成功，感谢支持壶记！',
        planKey: planKey,
      };
    } catch (e) {
      const err = e as Record<string, Object>;
      const code = err.code as number;

      if (code === iap.IAPErrorCode.USER_CANCELED) {
        return { success: false, message: '已取消购买' };
      }

      return { success: false, message: `购买失败：${(e as Error).message || '请检查网络'}` };
    }
  }

  // ===================== 恢复购买 =====================

  async restorePurchases(): Promise<PurchaseResult> {
    if (!this.context || !this.iapAvailable) {
      return { success: false, message: 'IAP 不可用' };
    }

    let restored = false;

    try {
      const param: iap.QueryPurchasesParameter = {
        productType: iap.ProductType.AUTORENEWABLE,
      };
      const result: iap.QueryPurchaseResult = await iap.queryPurchases(this.context, param);
      // purchaseDataList 是 string[]，每个元素是 JSON 字符串
      if (result.purchaseDataList && result.purchaseDataList.length > 0) {
        const latestData: Record<string, Object> = JSON.parse(result.purchaseDataList[0]) as Record<string, Object>;
        const pid = latestData['productId'] as string;
        if (pid) {
          const planKey = this.productIdToPlanKey(pid);
          await this.activateVip(planKey);
          restored = true;
        }
      }
    } catch (e) {
      console.warn('PaymentService: restore purchases failed', JSON.stringify(e));
    }

    if (restored) {
      return { success: true, message: '已恢复购买' };
    }
    return { success: false, message: '未找到可恢复的购买记录' };
  }

  // ===================== 内部方法 =====================

  private async activateVip(planKey: string): Promise<void> {
    const durationDays = planKey === 'year' ? 365 : 30;
    await UserService.getInstance().openVip(planKey, durationDays);
  }

  private productIdToPlanKey(productId: string): string {
    if (productId === IAPProducts.MONTH) return 'month';
    if (productId === IAPProducts.YEAR) return 'year';
    return 'month';
  }

  private async demoPurchase(planKey: string): Promise<PurchaseResult> {
    await this.activateVip(planKey);
    return {
      success: true,
      message: '已开通（演示模式，IAP 未配置）',
      planKey: planKey,
    };
  }
}
