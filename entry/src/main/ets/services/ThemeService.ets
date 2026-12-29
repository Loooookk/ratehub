import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { PrefKeys, ThemeMode, PREFS_NAME } from '../common/Constants';
import { SettingsService } from './SettingsService';

export class ThemeService {
  static initSync(context: common.UIAbilityContext): void {
    let mode = ThemeMode.SYSTEM;
    try {
      const saved = preferences.getPreferencesSync(context, { name: PREFS_NAME }).getSync(PrefKeys.THEME, mode);
      if (saved === ThemeMode.LIGHT || saved === ThemeMode.DARK) {
        mode = saved as string;
      }
      ThemeService.apply(context, mode);
    } catch {
      console.warn('Using system colors');
      mode = ThemeMode.SYSTEM;
    }
    AppStorage.setOrCreate<string>('app_theme_mode', mode);
  }

  static setMode(context: common.UIAbilityContext, mode: string): boolean {
    try {
      ThemeService.apply(context, mode);
      AppStorage.setOrCreate<string>('app_theme_mode', mode);
      SettingsService.putString(context, PrefKeys.THEME, mode);
      return true;
    } catch {
      return false;
    }
  }

  private static apply(context: common.UIAbilityContext, mode: string): void {
    const color = mode === ThemeMode.DARK ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK :
      mode === ThemeMode.LIGHT ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT :
        ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    try {
      context.getApplicationContext().setColorMode(color);
    } catch {
      throw new Error('Could not update app theme');
    }
  }
}
