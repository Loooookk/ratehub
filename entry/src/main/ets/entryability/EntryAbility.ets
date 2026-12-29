import { UIAbility, Configuration, ConfigurationConstant } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { FoldService } from '../services/FoldService';
import { ThemeService } from '../services/ThemeService';
import { LanguageService } from '../services/LanguageService';

export default class EntryAbility extends UIAbility {
  private folds: FoldService = new FoldService();
  private main?: window.Window;

  onCreate(): void {
    ThemeService.initSync(this.context);
    LanguageService.initSync(this.context);
  }

  private syncBars(config: Configuration): void {
    const dark = config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    if (this.main) {
      this.main.setWindowSystemBarProperties({
        statusBarColor: dark ? '#0B101D' : '#EAF1FE',
        navigationBarColor: dark ? '#121A2C' : '#F5F7FC',
        isStatusBarLightIcon: dark, isNavigationBarLightIcon: dark
      }).catch(() => console.warn('Using system bar colors'));
    }
  }

  onConfigurationUpdate(config: Configuration): void {
    LanguageService.syncLocale();
    this.syncBars(config);
    this.folds.sync();
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    try {
      this.main = windowStage.getMainWindowSync();
      this.main.setWindowLayoutFullScreen(false).catch(() => console.warn('Using default safe area'));
      this.syncBars(this.context.config);
      this.folds.attach(this.main);
    } catch {
      console.warn('Using system window layout');
    }
    windowStage.loadContent('pages/Index').catch(() => console.error('Could not open RateHub'));
  }

  onWindowStageDestroy(): void {
    this.folds.detach();
    this.main = undefined;
  }

  onForeground(): void {
    this.folds.sync();
    AppStorage.setOrCreate<boolean>('app_foreground', true);
  }

  onBackground(): void {
    AppStorage.setOrCreate<boolean>('app_foreground', false);
  }
}
