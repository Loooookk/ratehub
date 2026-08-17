/**
 * 汇率通 · 全局常量
 */

/** 应用偏好存储（@ohos.data.preferences）相关键 */
export const PREFS_NAME: string = 'ratehub_prefs';

export class PrefKeys {
  /** 主题模式: 'system' | 'light' | 'dark' */
  static readonly THEME: string = 'theme_mode';
  /** 已选货币列表（JSON 数组字符串） */
  static readonly SELECTED: string = 'selected_currencies';
  /** 基准货币代码 */
  static readonly BASE: string = 'base_currency';
  /** 汇率缓存（JSON） */
  static readonly RATE_CACHE: string = 'rate_cache';
  /** 汇率缓存时间戳（毫秒） */
  static readonly RATE_CACHE_TS: string = 'rate_cache_ts';
  /** 自动刷新间隔（分钟） */
  static readonly REFRESH_INTERVAL: string = 'refresh_interval_min';
  /** 自动刷新开关 */
  static readonly AUTO_REFRESH: string = 'auto_refresh';
  /** 用户是否已同意用户协议与隐私政策 */
  static readonly PRIVACY_AGREED: string = 'privacy_agreed';
  /** 界面语言: 'system' | 'zh' | 'en' */
  static readonly LANG: string = 'lang_mode';
  /** 汇率提醒列表（JSON 数组字符串） */
  static readonly ALERTS: string = 'rate_alerts';
}

export class ThemeMode {
  static readonly SYSTEM: string = 'system';
  static readonly LIGHT: string = 'light';
  static readonly DARK: string = 'dark';
}

export class LangMode {
  static readonly SYSTEM: string = 'system';
  static readonly ZH: string = 'zh';
  static readonly EN: string = 'en';
}

/** 汇率数据源（可插拔：后续可替换为付费实时源或自建代理） */
/**
 * VIP 高级功能开关（预留框架）
 * 当前为「免费体验期」：所有高级功能免费开放（个人开发者暂无法开通华为 IAP）。
 * 未来开通企业资质 + 华为应用内支付后，将此处改为 false 并接入 IAP 订阅校验，
 * 高级功能（走势图/提醒/全部币种/去广告）将自动进入付费门控。
 */
export const VIP_FREE_MODE: boolean = true;

/** 免费版可用币种数量上限（VIP_FREE_MODE=false 时生效） */
export const FREE_CURRENCY_LIMIT: number = 8;

export class RateSources {
  /** 主源：frankfurter.dev v2，免费无 Key、约 200 种货币、免署名、每日更新（响应为数组格式） */
  static readonly PRIMARY: string = 'https://api.frankfurter.dev/v2/rates?base=USD';
  /** 备源：open.er-api.com，约 160 种货币、每日更新（使用需保留署名，见 docs） */
  static readonly FALLBACK: string = 'https://open.er-api.com/v6/latest/USD';
  /**
   * 历史汇率时间序列（走势图数据源，frankfurter v1）：
   * 仅覆盖约 30 种 ECB 核心货币（CurrencyDef.core=true），工作日数据。
   * 示例: /v1/2026-08-01..2026-08-14?from=USD&symbols=CNY,KRW
   */
  static readonly HISTORY_PREFIX: string = 'https://api.frankfurter.dev/v1/';
}

/** 网络请求超时（毫秒） */
export const HTTP_TIMEOUT_MS: number = 8000;

/** 汇率缓存最大有效期：超过则该数据源视为过期（毫秒），默认 6 小时 */
export const CACHE_MAX_AGE_MS: number = 6 * 60 * 60 * 1000;

/** 默认自动刷新间隔（分钟）。免费源为每日更新，默认 6 小时平衡新鲜度与请求频率 */
export const DEFAULT_REFRESH_MIN: number = 360;

/** 可用刷新间隔选项（分钟） */
export const REFRESH_OPTIONS: number[] = [15, 30, 60, 180, 360];

/** 换算结果保留显示精度上限 */
export const MAX_CONVERT_DECIMALS: number = 6;

/** 应用版本号（与 AppScope/app.json5、module.json5 保持一致） */
export const APP_VERSION: string = '1.0.0';
