import { common } from '@kit.AbilityKit';
import { PrefKeys, REFRESH_OPTIONS, DEFAULT_REFRESH_MIN } from '../common/Constants';
import { SettingsService } from './SettingsService';
import { RateService } from './RateService';

export class NetworkPolicy {
  static ensureAllowed(): boolean {
    if (AppStorage.get<boolean>('app_network_allowed') === true) {
      return true;
    }
    AppStorage.setOrCreate<boolean>('app_ask_network', true);
    return false;
  }

  static async choose(ctx: common.Context, allow: boolean): Promise<boolean> {
    if (!allow) {
      AppStorage.setOrCreate<boolean>('app_network_allowed', false);
      RateService.cancelPending();
      AppStorage.setOrCreate<boolean>('app_refresh_failed', false);
    }
    const saved = await SettingsService.putString(ctx, PrefKeys.NETWORK_CHOICE, allow ? 'yes' : 'no');
    AppStorage.setOrCreate<boolean>('app_network_allowed', allow && saved);
    return saved;
  }

  static async restore(ctx: common.Context): Promise<void> {
    const auto = await SettingsService.getBoolean(ctx, PrefKeys.AUTO_REFRESH, true);
    const interval = await SettingsService.getNumber(ctx, PrefKeys.REFRESH_INTERVAL, DEFAULT_REFRESH_MIN);
    const choice = await SettingsService.getString(ctx, PrefKeys.NETWORK_CHOICE, '');
    AppStorage.setOrCreate<boolean>('app_auto_refresh', auto);
    AppStorage.setOrCreate<number>('app_interval', REFRESH_OPTIONS.includes(interval) ? interval : DEFAULT_REFRESH_MIN);
    AppStorage.setOrCreate<boolean>('app_network_allowed', choice === 'yes');
    AppStorage.setOrCreate<boolean>('app_ask_network', choice !== 'yes' && choice !== 'no');
  }

  static shouldRefresh(now: number, lastAttempt: number): boolean {
    if (!AppStorage.get<boolean>('app_network_allowed') || !AppStorage.get<boolean>('app_auto_refresh') ||
      AppStorage.get<boolean>('app_refreshing') || AppStorage.get<boolean>('app_foreground') !== true) {
      return false;
    }
    const last = AppStorage.get<number>('app_rate_ts') ?? 0;
    const minutes = AppStorage.get<number>('app_interval') ?? DEFAULT_REFRESH_MIN;
    const interval = REFRESH_OPTIONS.includes(minutes) ? minutes : DEFAULT_REFRESH_MIN;
    // Do not retry a failing connection every minute. Manual refresh is independent.
    if (lastAttempt > 0 && now >= lastAttempt && now - lastAttempt < 15 * 60000) {
      return false;
    }
    return last <= 0 || now < last || now - last >= interval * 60000;
  }
}
