import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { PREFS_NAME } from '../common/Constants';

export class SettingsService {
  static async getString(context: common.Context, key: string, def: string): Promise<string> {
    try {
      const v = preferences.getPreferencesSync(context, { name: PREFS_NAME }).getSync(key, def);
      return typeof v === 'string' ? v : def;
    } catch {
      return def;
    }
  }

  static async getNumber(context: common.Context, key: string, def: number): Promise<number> {
    try {
      const v = preferences.getPreferencesSync(context, { name: PREFS_NAME }).getSync(key, def);
      return typeof v === 'number' && Number.isFinite(v) ? v : def;
    } catch {
      return def;
    }
  }

  static async getBoolean(context: common.Context, key: string, def: boolean): Promise<boolean> {
    try {
      const v = preferences.getPreferencesSync(context, { name: PREFS_NAME }).getSync(key, def);
      return typeof v === 'boolean' ? v : def;
    } catch {
      return def;
    }
  }

  private static async save(context: common.Context, key: string, value: preferences.ValueType): Promise<boolean> {
    try {
      // Update the in-memory preference synchronously, preserving the order of rapid UI changes.
      const store = preferences.getPreferencesSync(context, { name: PREFS_NAME });
      store.putSync(key, value);
      await store.flush();
      return true;
    } catch {
      AppStorage.setOrCreate<boolean>('app_write_failed', true);
      return false;
    }
  }

  static putString(context: common.Context, key: string, value: string): Promise<boolean> {
    return SettingsService.save(context, key, value);
  }

  static putNumber(context: common.Context, key: string, value: number): Promise<boolean> {
    return SettingsService.save(context, key, value);
  }

  static putBoolean(context: common.Context, key: string, value: boolean): Promise<boolean> {
    return SettingsService.save(context, key, value);
  }
}

export class AppKeys {
  static readonly BASE: string = 'app_base_currency';
  static readonly SELECTED: string = 'app_selected_currencies';
  static readonly RATES: string = 'app_rates_json';
  static readonly RATE_TS: string = 'app_rate_ts';
  static readonly RATE_DATES: string = 'app_rate_dates';
  static readonly RATE_SOURCE: string = 'app_rate_source';
  static readonly REFRESHING: string = 'app_refreshing';
  static readonly THEME: string = 'app_theme_mode';
}
