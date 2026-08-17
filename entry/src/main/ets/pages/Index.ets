/**
 * 汇率通 · 主界面：换算 / 币种 / 设置 / 我的 四个 Tab
 */
import { common } from '@kit.AbilityKit';
import { ConvertTab } from '../components/ConvertTab';
import { CurrencyTab } from '../components/CurrencyTab';
import { SettingsTab } from '../components/SettingsTab';
import { MineTab } from '../components/MineTab';
import { AppKeys, SettingsService } from '../services/SettingsService';
import { RateService } from '../services/RateService';
import { PremiumService } from '../services/PremiumService';
import { DEFAULT_SELECTED } from '../model/Currency';
import { PrefKeys, ThemeMode, DEFAULT_REFRESH_MIN } from '../common/Constants';

@Entry
@Component
struct Index {
  private tabsController: TabsController = new TabsController();
  @State currentIndex: number = 0;

  aboutToAppear(): void {
    this.initAppData();
  }

  /** 从本地偏好恢复状态并初始化 AppStorage，必要时触发汇率刷新 */
  private async initAppData(): Promise<void> {
    const ctx = getContext(this) as common.UIAbilityContext;

    // 主题
    const theme = await SettingsService.getString(ctx, PrefKeys.THEME, ThemeMode.SYSTEM);
    AppStorage.setOrCreate<string>(AppKeys.THEME, theme);

    // VIP 权益状态（预留框架，当前免费体验期）
    PremiumService.init();

    // 基准货币与已选货币
    const base = await SettingsService.getString(ctx, PrefKeys.BASE, 'USD');
    const selJson = await SettingsService.getString(ctx, PrefKeys.SELECTED, '');
    let selected: string[] = [];
    try {
      if (selJson) {
        const arr = JSON.parse(selJson) as string[];
        if (Array.isArray(arr)) {
          selected = arr.filter((c: string) => typeof c === 'string' && c.length === 3);
        }
      }
    } catch (e) {
      selected = [];
    }
    if (selected.length === 0) {
      selected = [...DEFAULT_SELECTED];
    }
    if (!selected.includes(base)) {
      selected = [base, ...selected];
    }
    AppStorage.setOrCreate<string>(AppKeys.BASE, base);
    AppStorage.setOrCreate<string[]>(AppKeys.SELECTED, selected);

    // 汇率：先展示缓存，再按需刷新
    const cached = await RateService.loadFromCache(ctx);
    if (cached && Object.keys(cached.rates).length > 0) {
      RateService.pushToUI(cached, true);
    }
    const interval = await SettingsService.getNumber(ctx, PrefKeys.REFRESH_INTERVAL, DEFAULT_REFRESH_MIN);
    const stale = cached === null ||
      cached.timestamp === 0 ||
      (Date.now() - cached.timestamp) > interval * 60 * 1000;
    if (stale) {
      RateService.refresh(ctx);
    }
  }

  @Builder
  tabBarBuilder(icon: string, label: ResourceStr, index: number) {
    Column({ space: 2 }) {
      Text(icon)
        .fontSize(21)
        .fontColor(this.currentIndex === index ? $r('app.color.accent') : $r('app.color.tab_unselected'))
      Text(label)
        .fontSize(10)
        .fontColor(this.currentIndex === index ? $r('app.color.accent') : $r('app.color.tab_unselected'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 背景装饰光斑（供玻璃模糊"透视"，营造液态玻璃层次）
      Circle()
        .width(300)
        .height(300)
        .fill($r('app.color.accent_glow'))
        .blur(80)
        .position({ x: -110, y: -120 })
      Circle()
        .width(260)
        .height(260)
        .fill($r('app.color.accent_glow'))
        .blur(80)
        .position({ x: '72%', y: '62%' })

      Tabs({ barPosition: BarPosition.End, controller: this.tabsController }) {
        TabContent() {
          ConvertTab({ tabController: this.tabsController })
        }
        .tabBar(this.tabBarBuilder('⇄', $r('app.string.tab_convert'), 0))

        TabContent() {
          CurrencyTab()
        }
        .tabBar(this.tabBarBuilder('¥', $r('app.string.tab_currencies'), 1))

        TabContent() {
          SettingsTab()
        }
        .tabBar(this.tabBarBuilder('⚙', $r('app.string.tab_settings'), 2))

        TabContent() {
          MineTab()
        }
        .tabBar(this.tabBarBuilder('👤', $r('app.string.tab_mine'), 3))
      }
      .width('100%')
      .height('100%')
      .barHeight(58)
      .barBackgroundColor($r('app.color.glass_fill_weak'))
      .scrollable(false)
      .animationDuration(200)
      .onChange((index: number) => {
        this.currentIndex = index;
      })
    }
    .width('100%')
    .height('100%')
    .linearGradient({
      angle: 180,
      colors: [
        [$r('app.color.bg_gradient_top'), 0.0],
        [$r('app.color.bg_gradient_bottom'), 1.0],
      ],
    })
  }
}
