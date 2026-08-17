/**
 * 设置持久化服务：基于 @ohos.data.preferences 的轻量 KV 存储
 */
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export class SettingsService {
  private static async getStore(context: common.Context): Promise<preferences.Preferences> {
    return preferences.getPreferences(context, 'ratehub_prefs');
  }

  static async getString(context: common.Context, key: string, def: string): Promise<string> {
    try {
      const store = await SettingsService.getStore(context);
      return await store.get(key, def) as string;
    } catch (e) {
      console.error(`[Settings] getString(${key}) failed: ${JSON.stringify(e)}`);
      return def;
    }
  }

  static async putString(context: common.Context, key: string, value: string): Promise<void> {
    try {
      const store = await SettingsService.getStore(context);
      await store.put(key, value);
      await store.flush();
    } catch (e) {
      console.error(`[Settings] putString(${key}) failed: ${JSON.stringify(e)}`);
    }
  }

  static async getNumber(context: common.Context, key: string, def: number): Promise<number> {
    try {
      const store = await SettingsService.getStore(context);
      return await store.get(key, def) as number;
    } catch (e) {
      console.error(`[Settings] getNumber(${key}) failed: ${JSON.stringify(e)}`);
      return def;
    }
  }

  static async putNumber(context: common.Context, key: string, value: number): Promise<void> {
    try {
      const store = await SettingsService.getStore(context);
      await store.put(key, value);
      await store.flush();
    } catch (e) {
      console.error(`[Settings] putNumber(${key}) failed: ${JSON.stringify(e)}`);
    }
  }

  static async getBoolean(context: common.Context, key: string, def: boolean): Promise<boolean> {
    try {
      const store = await SettingsService.getStore(context);
      return await store.get(key, def) as boolean;
    } catch (e) {
      console.error(`[Settings] getBoolean(${key}) failed: ${JSON.stringify(e)}`);
      return def;
    }
  }

  static async putBoolean(context: common.Context, key: string, value: boolean): Promise<void> {
    try {
      const store = await SettingsService.getStore(context);
      await store.put(key, value);
      await store.flush();
    } catch (e) {
      console.error(`[Settings] putBoolean(${key}) failed: ${JSON.stringify(e)}`);
    }
  }
}

/** 与 UI 共享的应用级状态键（AppStorage） */
export class AppKeys {
  /** 当前基准货币代码（string） */
  static readonly BASE: string = 'app_base_currency';
  /** 已选货币（string[]） */
  static readonly SELECTED: string = 'app_selected_currencies';
  /** 汇率表 JSON（Record<string, number>，以 USD 为基准） */
  static readonly RATES: string = 'app_rates_json';
  /** 汇率更新时间（number，毫秒） */
  static readonly RATE_TS: string = 'app_rate_ts';
  /** 汇率数据源名称（string） */
  static readonly RATE_SOURCE: string = 'app_rate_source';
  /** 是否正在刷新（boolean） */
  static readonly REFRESHING: string = 'app_refreshing';
  /** 当前主题模式（string） */
  static readonly THEME: string = 'app_theme_mode';
  /** 登录用户邮箱（string，空为未登录） */
  static readonly USER_EMAIL: string = 'app_user_email';
}
