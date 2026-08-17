/**
 * VIP 高级权益服务（预留框架）
 *
 * 当前处于「免费体验期」：VIP_FREE_MODE=true，所有高级功能免费开放。
 * 未来接入华为应用内支付（需企业开发者资质）后的替换点仅两处：
 *  1. isVip()      —— 改为查询本地缓存的订阅状态（到期时间戳 + 服务端校验结果）
 *  2. refreshVip() —— 改为调用 IAP Kit 查询订阅关系并更新 AppStorage
 *
 * 高级功能门控点：
 *  - 全部币种解锁：CurrencyTab.addCurrency()（FREE_CURRENCY_LIMIT）
 *  - 历史走势图 / 汇率提醒：PremiumService.isVip() 检查
 *  - 去广告：接入广告 SDK 后在广告展示处检查
 */
import { VIP_FREE_MODE } from '../common/Constants';

export class PremiumService {
  private static initialized: boolean = false;

  /** 初始化权益状态并推送到 AppStorage（App 启动时调用） */
  static init(): void {
    if (!PremiumService.initialized) {
      AppStorage.setOrCreate<boolean>('app_vip_active', PremiumService.isVip());
      AppStorage.setOrCreate<string>('app_vip_expiry', VIP_FREE_MODE ? '免费体验期' : '');
      PremiumService.initialized = true;
    }
  }

  /** 是否高级会员（当前免费体验期恒为 true） */
  static isVip(): boolean {
    return VIP_FREE_MODE;
  }

  /** VIP 状态刷新入口（未来接 IAP 时实现订阅状态查询） */
  static refreshVip(): void {
    AppStorage.setOrCreate<boolean>('app_vip_active', PremiumService.isVip());
  }
}
