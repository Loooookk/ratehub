/**
 * 汇率通 · 入口 Ability
 */
import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { ThemeService } from '../services/ThemeService';
import { LanguageService } from '../services/LanguageService';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    // 1. 同步应用持久化的主题（浅色/深色/跟随系统），保证首帧配色正确
    ThemeService.initSync(this.context);
    // 1.1 同步应用语言（简体中文/English/跟随系统），保证首帧语言正确
    LanguageService.initSync(this.context);
    // 2. AGC 认证服务不在此初始化：
    //    隐私合规要求「用户同意《用户协议》与《隐私政策》前不得初始化会收集信息的 SDK」，
    //    因此改为懒初始化：登录页用户点击同意后由 AuthService.ensureInit() 完成。
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        console.error(`[EntryAbility] loadContent failed: ${JSON.stringify(err)}`);
        return;
      }
      console.info('[EntryAbility] loadContent succeeded');
    });
  }

  onWindowStageDestroy(): void {
  }

  onForeground(): void {
  }

  onBackground(): void {
  }
}
