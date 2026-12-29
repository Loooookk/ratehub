import { SkinService } from '../services/SkinService';
import { SkinPalette } from '../common/SkinPalette';
import { common } from '@kit.AbilityKit';
import { FoldSummary } from '../components/FoldSummary';
import { FoldPlan, Hinge } from '../model/FoldPlan';
import { ConvertTab } from '../components/ConvertTab';
import { CurrencyTab } from '../components/CurrencyTab';
import { SettingsTab } from '../components/SettingsTab';
import { AppKeys, SettingsService } from '../services/SettingsService';
import { RateService } from '../services/RateService';
import { NetworkPolicy } from '../services/NetworkPolicy';
import { Selection } from '../model/Selection';
import { PrefKeys } from '../common/Constants';
import { legalText } from '../common/LegalText';

@Entry
@Component
struct Index {
  @StorageLink('app_skin') skin: string = 'default';
  private tabsController: TabsController = new TabsController();
  private timer: number = -1;
  private lastAttempt: number = 0;
  @State currentIndex: number = 0;
  @State pressedTab: number = -1;
  @State ready: boolean = false;
  @State saving: boolean = false;
  @StorageLink('app_ask_network') ask: boolean = false;
  @StorageLink('app_document') documentName: string = '';
  @StorageLink('app_use_english') english: boolean = false;
  @StorageLink('app_write_failed') writeFailed: boolean = false;
  @StorageLink('app_foreground') @Watch('foregroundChanged') active: boolean = false;

  @StorageLink('app_fold_bounds') @Watch('reflow') bounds: string = '[]';
  @State plan: FoldPlan = new FoldPlan(0, 0, []);
  private areaWidth: number = 0;
  private areaHeight: number = 0;

  private reflow(): void {
    this.plan = new FoldPlan(this.areaWidth, this.areaHeight, JSON.parse(this.bounds) as Hinge[]);
  }

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  aboutToAppear(): void {
    this.initialize();
  }

  aboutToDisappear(): void {
    this.ready = false;
    this.stopTimer();
    RateService.cancelPending();
  }

  onBackPress(): boolean {
    if (this.documentName !== '') {
      this.documentName = '';
      return true;
    }
    if (this.ask) {
      if (!this.saving) {
        this.choose(false);
      }
      return true;
    }
    if (AppStorage.get<boolean>('app_converter_sheet')) {
      AppStorage.setOrCreate<boolean>('app_converter_sheet', false);
      return true;
    }
    if (this.currentIndex !== 0) {
      this.tabsController.changeIndex(0);
      return true;
    }
    return false;
  }

  private async initialize(): Promise<void> {
    const ctx = this.context();
    const base = await SettingsService.getString(ctx, PrefKeys.BASE, 'USD');
    const json = await SettingsService.getString(ctx, PrefKeys.SELECTED, '');
    const selection = Selection.restore(json, base);
    AppStorage.setOrCreate<string>(AppKeys.BASE, selection.base);
    AppStorage.setOrCreate<string[]>(AppKeys.SELECTED, selection.codes);
    const cache = await RateService.loadFromCache(ctx);
    RateService.pushToUI(cache, true);
    SkinService.sync(ctx);
    await NetworkPolicy.restore(ctx);
    this.ready = true;
    this.foregroundChanged();
  }

  private stopTimer(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private foregroundChanged(): void {
    this.stopTimer();
    if (this.active && this.ready) {
      SkinService.sync(this.context());
      this.refreshIfDue();
      this.timer = setInterval(() => this.refreshIfDue(), 60000);
    }
  }

  private refreshIfDue(): void {
    if (this.ready && NetworkPolicy.shouldRefresh(Date.now(), this.lastAttempt)) {
      this.refresh();
    }
  }

  private async refresh(): Promise<void> {
    this.lastAttempt = Date.now();
    const ok = await RateService.refresh(this.context());
    if (AppStorage.get<boolean>('app_network_allowed')) {
      AppStorage.setOrCreate<boolean>('app_refresh_failed', !ok);
    }
  }

  private async choose(allow: boolean): Promise<void> {
    if (this.saving) {
      return;
    }
    this.saving = true;
    const saved = await NetworkPolicy.choose(this.context(), allow);
    this.saving = false;
    this.ask = false;
    if (allow && saved && this.active) {
      this.refresh();
    }
  }

  private navForeground(skin: string, selected: boolean): ResourceColor {
    if (selected) {
      return skin === 'default' ? SkinPalette.accent(skin) : Color.White;
    }
    return SkinPalette.tabUnselected(skin);
  }

  private navTop(skin: string, selected: boolean, pressed: boolean): ResourceColor {
    if (!selected || skin === 'default') {
      return pressed ? SkinPalette.accentSoft(skin) : Color.Transparent;
    }
    return skin === 'glass' ? '#3467C3' : skin === 'celadon' ? '#157163' : '#B3355C';
  }

  private navBottom(skin: string, selected: boolean, pressed: boolean): ResourceColor {
    if (!selected || skin === 'default') {
      return pressed ? SkinPalette.accentSoft(skin) : Color.Transparent;
    }
    return skin === 'glass' ? '#2348A1' : skin === 'celadon' ? '#065448' : '#832B55';
  }

  @Builder
  navContents(icon: Resource, label: Resource, index: number) {
    Image(icon)
      .width(21).height(21)
      .fillColor(this.navForeground(this.skin, this.currentIndex === index))
    Text(label)
      .fontSize(12).maxLines(1).minFontSize(10).maxFontSize(12)
      .fontWeight(this.currentIndex === index ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.navForeground(this.skin, this.currentIndex === index))
  }

  @Builder
  tabIcon(icon: Resource, label: Resource, index: number) {
    // Keep the native tab hit target and system insets. Only the selection highlight is inset.
    Row() {
      Stack() {
        if (this.plan.main.height < 420 && this.plan.main.width >= 400) {
          Row({ space: 7 }) {
            this.navContents(icon, label, index)
          }.justifyContent(FlexAlign.Center)
        } else {
          Column({ space: 2 }) {
            this.navContents(icon, label, index)
          }.justifyContent(FlexAlign.Center)
        }
      }
      .width('88%').constraintSize({ maxWidth: 132 })
      .height(this.plan.main.height < 420 ? 42 : 52)
      .borderRadius(this.skin === 'celadon' ? 13 : 28)
      .linearGradient({ angle: this.skin === 'sunset' ? 120 : 170, colors: [
        [this.navTop(this.skin, this.currentIndex === index, this.pressedTab === index), 0],
        [this.navBottom(this.skin, this.currentIndex === index, this.pressedTab === index), 1]
      ] })
      .border({ radius: this.skin === 'celadon' ? 13 : 28, width: 1,
        color: this.skin === 'glass' && this.currentIndex === index ? '#CBFFFFFF' : Color.Transparent })
      .shadow({ radius: this.skin === 'glass' ? 8 : 4, offsetY: 2,
        color: this.skin !== 'default' && this.currentIndex === index ? SkinPalette.shadow(this.skin) : Color.Transparent })
      .scale({ x: this.pressedTab === index ? 0.94 : 1, y: this.pressedTab === index ? 0.94 : 1 })
    }
    .justifyContent(FlexAlign.Center).width('100%').height('100%')
    .linearGradient({ angle: 180, colors: [
      [this.skin === 'default' ? Color.Transparent : SkinPalette.glassBorder(this.skin), 0],
      [this.skin === 'default' ? Color.Transparent : SkinPalette.glassFillStrong(this.skin), 0.035],
      [this.skin === 'default' ? Color.Transparent : SkinPalette.bgGradientTop(this.skin), 1]
    ] })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.pressedTab = index;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel || event.type === TouchType.Move) {
        this.pressedTab = -1;
      }
    })
    .accessibilityGroup(true).accessibilityText(label)
  }

  @Builder
  consent() {
    Scroll() {
      Column({ space: 16 }) {
        Image($r('app.media.app_icon')).width(60).height(60).borderRadius(16)
        Text($r('app.string.consent_title')).fontSize(23).fontWeight(FontWeight.Bold)
          .fontColor(SkinPalette.textPrimary(this.skin))
        Text($r('app.string.consent_body')).fontSize(15).lineHeight(24)
          .fontColor(SkinPalette.textSecondary(this.skin)).width('100%')
        Text($r('app.string.consent_overseas')).fontSize(15).lineHeight(24)
          .fontColor(SkinPalette.textPrimary(this.skin)).width('100%')
        Row({ space: 8 }) {
          Button($r('app.string.privacy')).layoutWeight(1).fontSize(14).height(44)
            .backgroundColor(SkinPalette.accentSoft(this.skin)).fontColor(SkinPalette.accent(this.skin))
            .onClick(() => { this.documentName = 'privacy'; })
          Button($r('app.string.agreement')).layoutWeight(1).fontSize(14).height(44)
            .backgroundColor(SkinPalette.accentSoft(this.skin)).fontColor(SkinPalette.accent(this.skin))
            .onClick(() => { this.documentName = 'terms'; })
        }
        .width('100%')
        Button($r('app.string.consent_yes')).width('100%').height(48).fontSize(16)
          .backgroundColor(SkinPalette.actionBg(this.skin)).fontColor(Color.White)
          .enabled(!this.saving).onClick(() => { this.choose(true); })
        Button($r('app.string.consent_no')).width('100%').height(48).fontSize(16)
          .backgroundColor(SkinPalette.keyBg(this.skin)).fontColor(SkinPalette.textPrimary(this.skin))
          .enabled(!this.saving).onClick(() => { this.choose(false); })
      }
      .padding(22).width('100%').constraintSize({ maxWidth: 500 })
      .borderRadius(26).backgroundColor(SkinPalette.panel(this.skin))
    }
    .width('100%').height('100%').padding(16).backgroundColor(SkinPalette.bgGradientTop(this.skin))
  }

  @Builder
  legalPage() {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        Button($r('app.string.close_text')).height(44).fontSize(15)
          .backgroundColor(SkinPalette.accentSoft(this.skin)).fontColor(SkinPalette.accent(this.skin))
          .onClick(() => { this.documentName = ''; })
        Text(this.documentName === 'privacy' ? $r('app.string.privacy') : $r('app.string.agreement'))
          .fontSize(20).fontColor(SkinPalette.textPrimary(this.skin)).fontWeight(FontWeight.Bold).layoutWeight(1)
      }.width('100%')
      Scroll() {
        Text(legalText(this.documentName, this.english))
          .fontSize(15).fontColor(SkinPalette.textPrimary(this.skin)).lineHeight(25)
          .width('100%').copyOption(CopyOptions.LocalDevice).padding({ bottom: 28, right: 8 })
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    }
    .width('100%').constraintSize({ maxWidth: 740 }).height('100%').padding({ left: 20, right: 20, top: 12 })
    .backgroundColor(SkinPalette.panel(this.skin))
  }

  @Builder
  mainPanel() {
    Stack() {
      if (this.ready) {
        Column() {
          if (this.writeFailed) {
            Text($r('app.string.storage_error')).fontSize(14).padding(12).fontColor($r('app.color.danger'))
              .onClick(() => { this.writeFailed = false; })
          }
          Tabs({ barPosition: BarPosition.End, controller: this.tabsController }) {
            TabContent() {
              ConvertTab({ tabController: this.tabsController })
            }.tabBar(this.tabIcon($r('app.media.tab_swap'), $r('app.string.tab_convert'), 0))
            TabContent() {
              CurrencyTab()
            }.tabBar(this.tabIcon($r('app.media.tab_list'), $r('app.string.tab_currencies'), 1))
            TabContent() {
              SettingsTab()
            }.tabBar(this.tabIcon($r('app.media.tab_settings'), $r('app.string.tab_settings'), 2))
          }
          .width('100%').layoutWeight(1).barHeight(this.plan.main.height < 420 ? 48 : 62)
          .barBackgroundColor(this.skin === 'default' ? SkinPalette.panel(this.skin) : SkinPalette.glassFillStrong(this.skin))
          .scrollable(false).animationDuration(180)
          .onChange((index: number) => {
            this.currentIndex = index;
            if (index !== 0) {
              AppStorage.setOrCreate<boolean>('app_converter_sheet', false);
            }
          })
        }
        .width('100%').height('100%').constraintSize({ maxWidth: 1280 })
        .visibility(this.ask || this.documentName !== '' ? Visibility.Hidden : Visibility.Visible)
        if (this.documentName !== '') {
          this.legalPage()
        } else if (this.ask) {
          this.consent()
        }
      } else {
        LoadingProgress().width(32).height(32).color(SkinPalette.accent(this.skin))
      }
    }
    .width('100%').height('100%')
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.skin !== 'default') {
        Image(SkinPalette.artwork(this.skin)).width('100%').height('100%').objectFit(ImageFit.Cover)
          .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        Column().width('100%').height('100%').backgroundColor(SkinPalette.bgGradientTop(this.skin))
          .opacity(this.skin === 'glass' ? 0.30 : 0.38).hitTestBehavior(HitTestMode.None)
      }
      Stack() {
        this.mainPanel()
      }
      .width(this.plan.main.width || '100%').height(this.plan.main.height || '100%')
      .position({ x: this.plan.main.x, y: this.plan.main.y })
      .clip(true)
      if (this.plan.side && this.ready && !this.ask && this.documentName === '') {
        Stack() {
          FoldSummary()
        }
        .width(this.plan.side.width).height(this.plan.side.height)
        .position({ x: this.plan.side.x, y: this.plan.side.y })
        .clip(true)
      }
    }
    .width('100%').height('100%')
    .onAreaChange((previous: Area, next: Area) => {
      this.areaWidth = Number(next.width);
      this.areaHeight = Number(next.height);
      this.reflow();
    })
    .linearGradient({ angle: 180, colors: [
      [SkinPalette.bgGradientTop(this.skin), 0.0], [SkinPalette.bgGradientBottom(this.skin), 1.0]
    ] })
  }
}
