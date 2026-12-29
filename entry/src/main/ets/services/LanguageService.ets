import { i18n } from '@kit.LocalizationKit';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { PrefKeys, LangMode, PREFS_NAME } from '../common/Constants';
import { SettingsService } from './SettingsService';

export class LanguageService {
  static syncLocale(): void {
    const lang = i18n.System.getAppPreferredLanguage();
    const active = lang && lang !== 'default' ? lang : i18n.System.getSystemLanguage();
    AppStorage.setOrCreate<boolean>('app_use_english', active.toLowerCase().startsWith('en'));
  }

  static initSync(context: common.UIAbilityContext): void {
    let mode = LangMode.SYSTEM;
    try {
      const value = preferences.getPreferencesSync(context, { name: PREFS_NAME }).getSync(PrefKeys.LANG, mode);
      if (value === LangMode.EN || value === LangMode.ZH) {
        mode = value as string;
      }
    } catch {
      console.warn('Language preference unavailable');
    }
    AppStorage.setOrCreate<string>('app_lang_mode', mode);
    LanguageService.syncLocale();
  }

  static setMode(context: common.UIAbilityContext, mode: string): boolean {
    try {
      i18n.System.setAppPreferredLanguage(mode === LangMode.ZH ? 'zh-Hans' : mode === LangMode.EN ? 'en-US' : 'default');
      AppStorage.setOrCreate<string>('app_lang_mode', mode);
      if (mode !== LangMode.SYSTEM) {
        AppStorage.setOrCreate<boolean>('app_use_english', mode === LangMode.EN);
      }
      SettingsService.putString(context, PrefKeys.LANG, mode);
      return true;
    } catch {
      return false;
    }
  }
}
