/**
 * 语言服务：简体中文 / English / 跟随系统
 *
 * 原理：
 *  - i18n.System.setAppPreferredLanguage() 设置应用偏好语言（不影响系统语言）：
 *      'zh-Hans' / 'en-US' 立即生效；'default' 清除偏好语言、恢复跟随系统（下次启动生效）。
 *  - 界面文字全部走 resources（base=中文、en_US=英文）限定目录，切换后系统自动重新匹配资源。
 *  - 系统会持久化应用偏好语言；本服务同时把选择写入 preferences 供设置页展示选中态。
 */
import { i18n } from '@kit.LocalizationKit';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { PrefKeys, LangMode } from '../common/Constants';

export class LanguageService {
  private static store(context: common.Context): preferences.Preferences {
    return preferences.getPreferencesSync(context, { name: 'ratehub_prefs' });
  }

  /** 应用启动时（onCreate，UI 渲染前）同步应用语言选择 */
  static initSync(context: common.UIAbilityContext): string {
    const mode = LanguageService.store(context).getSync(PrefKeys.LANG, LangMode.SYSTEM) as string;
    LanguageService.apply(mode);
    return mode;
  }

  /** 切换语言并持久化 */
  static setMode(context: common.UIAbilityContext, mode: string): void {
    LanguageService.apply(mode);
    const pref = LanguageService.store(context);
    pref.putSync(PrefKeys.LANG, mode);
    pref.flush();
  }

  private static apply(mode: string): void {
    try {
      if (mode === LangMode.ZH) {
        i18n.System.setAppPreferredLanguage('zh-Hans');
      } else if (mode === LangMode.EN) {
        i18n.System.setAppPreferredLanguage('en-US');
      } else {
        // 清除偏好语言 → 跟随系统（下次启动生效）
        i18n.System.setAppPreferredLanguage('default');
      }
      console.info(`[Lang] apply mode=${mode}`);
    } catch (e) {
      console.error(`[Lang] setAppPreferredLanguage failed: ${JSON.stringify(e)}`);
    }
  }
}
