/**
 * 主题管理服务：浅色 / 深色 / 跟随系统
 *
 * 原理：
 *  - ApplicationContext.setColorMode() 强制整个应用使用指定配色，立即生效、无需重启，
 *    但不持久化；跟随系统时调用 COLOR_MODE_NOT_SET 恢复默认。
 *  - 界面颜色全部使用 resources/base（浅色）与 resources/dark（深色）限定目录，
 *    切换后系统自动重新匹配资源。
 */
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { PrefKeys, ThemeMode } from '../common/Constants';

export class ThemeService {
  private static store(context: common.Context): preferences.Preferences {
    return preferences.getPreferencesSync(context, { name: 'ratehub_prefs' });
  }

  /** 应用启动时（onCreate，UI 渲染前）同步读取并应用主题，避免闪色 */
  static initSync(context: common.UIAbilityContext): string {
    const mode = ThemeService.store(context).getSync(PrefKeys.THEME, ThemeMode.SYSTEM) as string;
    ThemeService.apply(context, mode);
    return mode;
  }

  /** 切换主题并持久化 */
  static setMode(context: common.UIAbilityContext, mode: string): void {
    ThemeService.apply(context, mode);
    const pref = ThemeService.store(context);
    pref.putSync(PrefKeys.THEME, mode);
    pref.flush();
  }

  private static apply(context: common.UIAbilityContext, mode: string): void {
    const app = context.getApplicationContext();
    if (mode === ThemeMode.LIGHT) {
      app.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    } else if (mode === ThemeMode.DARK) {
      app.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    } else {
      app.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    }
    console.info(`[Theme] apply mode=${mode}`);
  }
}
