import { SkinPicker } from './SkinPicker';
import { SkinPalette } from '../common/SkinPalette';
import { common } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { HistorySettings } from './HistorySettings';
import { AlertSettings } from './AlertSettings';
import { GlassCard } from './GlassCard';
import { SettingsService, AppKeys } from '../services/SettingsService';
import { RateService } from '../services/RateService';
import { ThemeService } from '../services/ThemeService';
import { LanguageService } from '../services/LanguageService';
import { NetworkPolicy } from '../services/NetworkPolicy';
import { PrefKeys, ThemeMode, LangMode, DEFAULT_REFRESH_MIN, REFRESH_OPTIONS, APP_VERSION, FILING_NUMBER } from '../common/Constants';
import { SUPPORT_EMAIL } from '../common/LegalText';

@Component
export struct SettingsTab {
  @StorageLink('app_skin') skin: string = 'default';
  @StorageLink('app_theme_mode') theme: string = ThemeMode.SYSTEM;
  @StorageLink('app_lang_mode') language: string = LangMode.SYSTEM;
  @StorageLink('app_network_allowed') online: boolean = false;
  @StorageLink('app_auto_refresh') autoRefresh: boolean = true;
  @StorageLink('app_interval') minutes: number = DEFAULT_REFRESH_MIN;
  @StorageLink('app_rate_ts') fetchedAt: number = 0;
  @State clearConfirm: boolean = false;
  @State langRestart: boolean = false;
  @State saving: boolean = false;

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private toast(message: Resource): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch {
      console.warn('Toast unavailable');
    }
  }

  private async toggleNetwork(value: boolean): Promise<void> {
    if (this.saving || value === this.online) {
      return;
    }
    if (value) {
      NetworkPolicy.ensureAllowed();
    } else {
      this.saving = true;
      await NetworkPolicy.choose(this.context(), false);
      this.saving = false;
    }
  }

  private async clearRates(): Promise<void> {
    this.clearConfirm = false;
    RateService.cancelPending();
    AppStorage.setOrCreate<string>(AppKeys.RATES, '{}');
    AppStorage.setOrCreate<string>(AppKeys.RATE_DATES, '{}');
    AppStorage.setOrCreate<string>(AppKeys.RATE_SOURCE, '');
    AppStorage.setOrCreate<number>(AppKeys.RATE_TS, 0);
    AppStorage.setOrCreate<boolean>('app_refresh_failed', false);
    if (await SettingsService.putString(this.context(), PrefKeys.RATE_CACHE, '')) {
      this.toast($r('app.string.cleared'));
    }
  }

  private async copyContact(): Promise<void> {
    try {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, SUPPORT_EMAIL));
      this.toast($r('app.string.copy_ok'));
    } catch {
      this.toast($r('app.string.error_setting'));
    }
  }

  private label(value: number): Resource {
    if (value === 60) {
      return $r('app.string.hour1');
    } else if (value === 180) {
      return $r('app.string.hour3');
    } else if (value === 360) {
      return $r('app.string.hour6');
    } else if (value === 720) {
      return $r('app.string.hour12');
    }
    return $r('app.string.hour24');
  }

  @Builder
  section(title: Resource) {
    Text(title).fontSize(14).fontWeight(FontWeight.Bold).fontColor(SkinPalette.accent(this.skin))
      .width('100%').padding({ top: 3, bottom: 4 })
  }

  @Builder
  note(content: Resource) {
    Text(content).fontSize(13).lineHeight(20).fontColor(SkinPalette.textSecondary(this.skin)).width('100%')
  }

  @Builder
  option(label: ResourceStr, kind: string, mode: string) {
    Button({ type: ButtonType.Normal }) {
      Text(label).fontSize(14).fontWeight(FontWeight.Medium).maxLines(2)
        .fontColor(((kind === 'theme' ? this.theme : this.language) === mode) ? Color.White : SkinPalette.textPrimary(this.skin)).textAlign(TextAlign.Center)
    }
    .layoutWeight(1).constraintSize({ minHeight: 46 }).padding({ left: 3, right: 3, top: 6, bottom: 6 })
    .backgroundColor(((kind === 'theme' ? this.theme : this.language) === mode) ? SkinPalette.actionBg(this.skin) : SkinPalette.keyBg(this.skin)).borderRadius(14)
    .onClick(() => {
      if (kind === 'theme') {
        if (!ThemeService.setMode(this.context(), mode)) {
          this.toast($r('app.string.error_setting'));
        }
      } else if (LanguageService.setMode(this.context(), mode)) {
        this.langRestart = mode === LangMode.SYSTEM;
      } else {
        this.toast($r('app.string.error_setting'));
      }
    })
  }

  @Builder
  documentLink(label: Resource, key: string) {
    Row() {
      Text(label).fontSize(16).fontColor(SkinPalette.textPrimary(this.skin)).layoutWeight(1)
      Text('›').fontSize(22).fontColor(SkinPalette.textSecondary(this.skin))
    }
    .width('100%').constraintSize({ minHeight: 44 }).accessibilityGroup(true)
    .onClick(() => { AppStorage.setOrCreate<string>('app_document', key); })
  }

  @Builder
  onlineOptions() {
    this.section($r('app.string.connection'))
    Row({ space: 8 }) {
      Text($r('app.string.online')).fontSize(16).layoutWeight(1).fontColor(SkinPalette.textPrimary(this.skin))
      // An explicit button keeps the switch from appearing enabled before the user consents.
      Button() {
        Row() {
          Circle().width(23).height(23).fill(Color.White)
        }
        .width(50).height(30).padding(3)
        .justifyContent(this.online ? FlexAlign.End : FlexAlign.Start)
        .backgroundColor(this.online ? SkinPalette.actionBg(this.skin) : SkinPalette.tabUnselected(this.skin)).borderRadius(16)
      }
      .height(44).width(54).backgroundColor(Color.Transparent).enabled(!this.saving)
      .accessibilityText(this.online ? $r('app.string.online_hint') : $r('app.string.offline_hint'))
      .onClick(() => { this.toggleNetwork(!this.online); })
    }.width('100%')
    if (this.online) {
      this.note($r('app.string.online_hint'))
    } else {
      this.note($r('app.string.offline_hint'))
    }
    if (this.online) {
      Divider().color(SkinPalette.divider(this.skin)).margin({ top: 6, bottom: 6 })
      Row({ space: 8 }) {
        Text($r('app.string.auto')).fontSize(16).layoutWeight(1).fontColor(SkinPalette.textPrimary(this.skin))
        Toggle({ type: ToggleType.Switch, isOn: this.autoRefresh })
          .selectedColor(SkinPalette.actionBg(this.skin)).accessibilityText($r('app.string.auto'))
          .onChange((on: boolean) => {
            this.autoRefresh = on;
            SettingsService.putBoolean(this.context(), PrefKeys.AUTO_REFRESH, on);
          })
      }.width('100%').constraintSize({ minHeight: 44 })
      this.note($r('app.string.manual_hint'))
      if (this.autoRefresh) {
        Text($r('app.string.interval')).fontSize(14).fontColor(SkinPalette.textSecondary(this.skin))
          .margin({ top: 10 }).width('100%')
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(REFRESH_OPTIONS, (min: number) => {
            Button(this.label(min)).height(42).fontSize(14).margin({ right: 6, bottom: 6 })
              .fontColor(this.minutes === min ? Color.White : SkinPalette.textPrimary(this.skin))
              .backgroundColor(this.minutes === min ? SkinPalette.actionBg(this.skin) : SkinPalette.keyBg(this.skin))
              .onClick(() => {
                this.minutes = min;
                SettingsService.putNumber(this.context(), PrefKeys.REFRESH_INTERVAL, min);
              })
          }, (min: number) => min.toString())
        }.width('100%')
      }
    }
    if (this.clearConfirm) {
      this.confirmation()
    } else if (this.fetchedAt > 0) {
      Button($r('app.string.remove_cache')).width('100%').height(44).fontSize(15)
        .fontColor($r('app.color.danger')).backgroundColor(SkinPalette.keyBg(this.skin))
        .onClick(() => { this.clearConfirm = true; })
    }
  }

  @Builder
  confirmation() {
      Column({ space: 16 }) {
        Text($r('app.string.remove_cache')).fontSize(18).fontWeight(FontWeight.Bold)
          .fontColor(SkinPalette.textPrimary(this.skin))
        this.note($r('app.string.remove_note'))
        Row({ space: 10 }) {
          Button($r('app.string.cancel')).layoutWeight(1).height(48).fontColor(SkinPalette.textPrimary(this.skin))
            .backgroundColor(SkinPalette.keyBg(this.skin)).onClick(() => { this.clearConfirm = false; })
          Button($r('app.string.confirm_clear')).layoutWeight(1).height(48).fontColor(Color.White)
            .backgroundColor('#B42F40').onClick(() => { this.clearRates(); })
        }.width('100%')
      }.padding({ top: 8, bottom: 6 }).width('100%')
  }

  build() {
    Column() {
      Text($r('app.string.tab_settings')).fontSize(25).fontWeight(FontWeight.Bold).fontColor(SkinPalette.textPrimary(this.skin))
        .width('100%').padding({ left: 20, right: 20, top: 14, bottom: 12 })
      Scroll() {
        Column({ space: 14 }) {
          GlassCard() {
            Column({ space: 8 }) {
              this.section($r('app.string.theme'))
              Row({ space: 6 }) {
                this.option($r('app.string.system'), 'theme', ThemeMode.SYSTEM)
                this.option($r('app.string.light'), 'theme', ThemeMode.LIGHT)
                this.option($r('app.string.dark'), 'theme', ThemeMode.DARK)
              }.width('100%')
              Divider().color(SkinPalette.divider(this.skin)).margin({ top: 8, bottom: 4 })
              SkinPicker()
              Divider().color(SkinPalette.divider(this.skin)).margin({ top: 8, bottom: 4 })
              this.section($r('app.string.language'))
              Row({ space: 6 }) {
                this.option($r('app.string.system'), 'language', LangMode.SYSTEM)
                this.option('简体中文', 'language', LangMode.ZH)
                this.option('English', 'language', LangMode.EN)
              }.width('100%')
              if (this.langRestart) {
                this.note($r('app.string.lang_note'))
              }
            }.width('100%').padding(16)
          }
          GlassCard() {
            Column({ space: 8 }) {
              this.onlineOptions()
            }.width('100%').padding(16)
          }
          GlassCard() {
            Column() {
              HistorySettings()
            }.width('100%').padding(16)
          }
          AlertSettings()
          GlassCard() {
            Column({ space: 8 }) {
              this.section($r('app.string.sources'))
              this.note($r('app.string.source_text'))
              this.note($r('app.string.reference'))
              Hyperlink('https://frankfurter.dev/', 'Frankfurter').color(SkinPalette.accent(this.skin)).width('100%')
              Hyperlink('https://www.exchangerate-api.com', 'Rates By Exchange Rate API')
                .color(SkinPalette.accent(this.skin)).width('100%')
            }.width('100%').padding(16)
          }
          GlassCard() {
            Column({ space: 4 }) {
              this.section($r('app.string.privacy_controls'))
              this.documentLink($r('app.string.privacy'), 'privacy')
              this.documentLink($r('app.string.agreement'), 'terms')
              Divider().color(SkinPalette.divider(this.skin))
              Row({ space: 6 }) {
                Text($r('app.string.contact')).fontSize(14).fontColor(SkinPalette.textPrimary(this.skin)).layoutWeight(1)
                Text(SUPPORT_EMAIL).fontSize(14).fontColor(SkinPalette.accent(this.skin))
              }.width('100%').constraintSize({ minHeight: 48 }).accessibilityText($r('app.string.copy_email'))
              .onClick(() => { this.copyContact(); })
              if (FILING_NUMBER !== '') {
                Hyperlink('https://beian.miit.gov.cn/', FILING_NUMBER).color(SkinPalette.accent(this.skin))
              }
            }.width('100%').padding(16)
          }
          Text('RateHub  ·  ' + APP_VERSION).fontSize(13).fontColor(SkinPalette.textTertiary(this.skin))
        }.width('100%').padding({ left: 16, right: 16, top: 2, bottom: 22 })
      }.layoutWeight(1).width('100%')
    }
    .width('100%').height('100%').constraintSize({ maxWidth: 660 })
  }
}
