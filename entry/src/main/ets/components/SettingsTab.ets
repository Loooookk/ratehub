/**
 * 设置页：外观主题（浅色/深色/跟随系统）、汇率刷新、关于
 */
import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { AlertService, AlertItem } from '../services/AlertService';
import { getCurrency } from '../model/Currency';
import { GlassCard } from './GlassCard';
import { SettingsService } from '../services/SettingsService';
import { RateService } from '../services/RateService';
import { ThemeService } from '../services/ThemeService';
import { LanguageService } from '../services/LanguageService';
import { formatUpdateTime } from '../model/Currency';
import { PrefKeys, ThemeMode, LangMode, DEFAULT_REFRESH_MIN, REFRESH_OPTIONS, APP_VERSION } from '../common/Constants';
import { PRIVACY_POLICY_TEXT, USER_AGREEMENT_TEXT, SUPPORT_EMAIL } from '../common/LegalText';

@Component
export struct SettingsTab {
  @StorageLink('app_theme_mode') theme: string = ThemeMode.SYSTEM;
  @StorageLink('app_rate_ts') rateTs: number = 0;
  @StorageLink('app_rate_source') rateSource: string = '';
  @StorageLink('app_refreshing') refreshing: boolean = false;
  @State autoRefresh: boolean = true;
  @State intervalMin: number = DEFAULT_REFRESH_MIN;
  @State langMode: string = LangMode.SYSTEM;
  @State showLegal: boolean = false;
  @State legalKind: string = 'privacy'; // 'privacy' | 'agreement'
  @State alerts: AlertItem[] = [];
  @State showAlertSheet: boolean = false;
  @State alertTarget: string = 'CNY';
  @State alertRate: string = '';
  @State alertDir: string = 'above';
  @StorageLink('app_base_currency') base: string = 'USD';
  @StorageLink('app_selected_currencies') selected: string[] = [];

  aboutToAppear(): void {
    this.loadSettings();
  }

  private async loadSettings(): Promise<void> {
    const ctx = getContext(this) as common.UIAbilityContext;
    this.autoRefresh = await SettingsService.getBoolean(ctx, PrefKeys.AUTO_REFRESH, true);
    this.intervalMin = await SettingsService.getNumber(ctx, PrefKeys.REFRESH_INTERVAL, DEFAULT_REFRESH_MIN);
    this.langMode = await SettingsService.getString(ctx, PrefKeys.LANG, LangMode.SYSTEM);
    this.alerts = await AlertService.list(ctx);
  }

  private changeTheme(mode: string): void {
    this.theme = mode;
    ThemeService.setMode(getContext(this) as common.UIAbilityContext, mode);
  }

  private changeLanguage(mode: string): void {
    this.langMode = mode;
    LanguageService.setMode(getContext(this) as common.UIAbilityContext, mode);
    if (mode === LangMode.SYSTEM) {
      // 'default'（跟随系统）按官方文档在下次启动后生效
      promptAction.showToast({ message: $r('app.string.lang_system_restart') });
    }
  }

  private async addAlert(): Promise<void> {
    const v = parseFloat(this.alertRate);
    if (isNaN(v) || v <= 0) {
      promptAction.showToast({ message: $r('app.string.alert_rate_invalid') });
      return;
    }
    const item = new AlertItem();
    item.base = this.base;
    item.target = this.alertTarget;
    item.rate = v;
    item.direction = this.alertDir;
    await AlertService.add(getContext(this) as common.UIAbilityContext, item);
    this.alerts = await AlertService.list(getContext(this) as common.UIAbilityContext);
    this.showAlertSheet = false;
    this.alertRate = '';
    promptAction.showToast({ message: $r('app.string.alert_saved') });
  }

  private async removeAlert(index: number): Promise<void> {
    const ctx = getContext(this) as common.UIAbilityContext;
    await AlertService.removeAt(ctx, index);
    this.alerts = await AlertService.list(ctx);
  }

  private openLegal(kind: string): void {
    this.legalKind = kind;
    this.showLegal = true;
  }

  private copySupportEmail(): void {
    const paste = pasteboard.getSystemPasteboard();
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, SUPPORT_EMAIL);
    paste.setData(data).then(() => {
      promptAction.showToast({ message: $r('app.string.copied') });
    }).catch((err: BusinessError) => {
      console.error(`[Settings] copy email failed: ${JSON.stringify(err)}`);
    });
  }

  private intervalLabel(min: number): ResourceStr {
    if (min === 15) {
      return $r('app.string.every_15m');
    }
    if (min === 30) {
      return $r('app.string.every_30m');
    }
    if (min === 60) {
      return $r('app.string.every_1h');
    }
    if (min === 180) {
      return $r('app.string.every_3h');
    }
    return $r('app.string.every_6h');
  }

  @Builder
  ThemeOptionRow(label: ResourceStr, mode: string) {
    Row({ space: 10 }) {
      Text(label)
        .fontSize(15)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      if (this.theme === mode) {
        Text('✓')
          .fontSize(17)
          .fontColor($r('app.color.accent'))
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 13, bottom: 13 })
    .borderRadius(14)
    .backgroundColor($r('app.color.glass_fill_weak'))
    .onClick(() => {
      this.changeTheme(mode);
    })
  }

  @Builder
  LangOptionRow(label: ResourceStr, mode: string) {
    Row({ space: 10 }) {
      Text(label)
        .fontSize(15)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      if (this.langMode === mode) {
        Text('✓')
          .fontSize(17)
          .fontColor($r('app.color.accent'))
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 13, bottom: 13 })
    .borderRadius(14)
    .backgroundColor($r('app.color.glass_fill_weak'))
    .onClick(() => {
      this.changeLanguage(mode);
    })
  }

  @Builder
  IntervalRow(min: number) {
    Row({ space: 10 }) {
      Text(this.intervalLabel(min))
        .fontSize(15)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      if (this.intervalMin === min) {
        Text('✓')
          .fontSize(17)
          .fontColor($r('app.color.accent'))
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 13, bottom: 13 })
    .borderRadius(14)
    .backgroundColor($r('app.color.glass_fill_weak'))
    .onClick(() => {
      this.intervalMin = min;
      const ctx = getContext(this) as common.UIAbilityContext;
      SettingsService.putNumber(ctx, PrefKeys.REFRESH_INTERVAL, min);
    })
  }

  @Builder
  AlertSheet() {
    Column({ space: 12 }) {
      Text($r('app.string.alert_target'))
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
      // 目标货币 chips
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
        ForEach(this.selected, (code: string) => {
          Text(code)
            .fontSize(13)
            .fontColor(this.alertTarget === code ? $r('app.color.text_on_accent') : $r('app.color.text_primary'))
            .backgroundColor(this.alertTarget === code ? $r('app.color.accent') : $r('app.color.glass_fill_weak'))
            .padding({ left: 14, right: 14, top: 7, bottom: 7 })
            .borderRadius(16)
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.alertTarget = code;
            })
        }, (code: string) => code)
      }
      .width('100%')

      TextInput({ text: this.alertRate, placeholder: $r('app.string.alert_rate_hint') })
        .fontSize(15)
        .fontColor($r('app.color.text_primary'))
        .placeholderColor($r('app.color.text_tertiary'))
        .caretColor($r('app.color.accent'))
        .backgroundColor($r('app.color.glass_fill_weak'))
        .borderRadius(14)
        .height(46)
        .padding({ left: 14, right: 14 })
        .onChange((v: string) => {
          let clean = v.replace(/[^0-9.]/g, '');
          const parts = clean.split('.');
          if (parts.length > 2) {
            clean = `${parts[0]}.${parts.slice(1).join('')}`;
          }
          this.alertRate = clean;
        })

      Row({ space: 10 }) {
        Text($r('app.string.alert_above'))
          .fontSize(14)
          .fontColor(this.alertDir === 'above' ? $r('app.color.text_on_accent') : $r('app.color.text_primary'))
          .backgroundColor(this.alertDir === 'above' ? $r('app.color.accent') : $r('app.color.glass_fill_weak'))
          .padding({ left: 18, right: 18, top: 9, bottom: 9 })
          .borderRadius(18)
          .onClick(() => {
            this.alertDir = 'above';
          })
        Text($r('app.string.alert_below'))
          .fontSize(14)
          .fontColor(this.alertDir === 'below' ? $r('app.color.text_on_accent') : $r('app.color.text_primary'))
          .backgroundColor(this.alertDir === 'below' ? $r('app.color.accent') : $r('app.color.glass_fill_weak'))
          .padding({ left: 18, right: 18, top: 9, bottom: 9 })
          .borderRadius(18)
          .onClick(() => {
            this.alertDir = 'below';
          })
      }

      Button() {
        Text($r('app.string.alert_save'))
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_on_accent'))
      }
      .width('100%')
      .height(46)
      .backgroundColor($r('app.color.accent'))
      .borderRadius(23)
      .onClick(() => {
        this.addAlert();
      })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20, top: 16 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  LegalSheet() {
    Column() {
      Scroll() {
        Text(this.legalKind === 'privacy' ? PRIVACY_POLICY_TEXT : USER_AGREEMENT_TEXT)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(20)
          .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20 })
  }

  build() {
    Column() {
      Text($r('app.string.tab_settings'))
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
        .padding({ left: 20, right: 20, top: 12, bottom: 4 })

      Scroll() {
        Column({ space: 12 }) {
          // 外观主题
          GlassCard({ radius: 22 }) {
            Column({ space: 8 }) {
              Text($r('app.string.theme'))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              this.ThemeOptionRow($r('app.string.theme_system'), ThemeMode.SYSTEM)
              this.ThemeOptionRow($r('app.string.theme_light'), ThemeMode.LIGHT)
              this.ThemeOptionRow($r('app.string.theme_dark'), ThemeMode.DARK)
            }
            .padding(14)
            .alignItems(HorizontalAlign.Start)
          }

          // 语言
          GlassCard({ radius: 22 }) {
            Column({ space: 8 }) {
              Text($r('app.string.language'))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              this.LangOptionRow($r('app.string.lang_system'), LangMode.SYSTEM)
              this.LangOptionRow('简体中文', LangMode.ZH)
              this.LangOptionRow('English', LangMode.EN)
            }
            .padding(14)
            .alignItems(HorizontalAlign.Start)
          }

          // 汇率提醒（高级功能 · 免费体验期开放）
          GlassCard({ radius: 22 }) {
            Column({ space: 8 }) {
              Text($r('app.string.rate_alert'))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              if (this.alerts.length === 0) {
                Text($r('app.string.alert_empty'))
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
                  .width('100%')
                  .padding({ left: 16, right: 16, top: 10, bottom: 10 })
              }

              ForEach(this.alerts, (item: AlertItem, index: number) => {
                Row({ space: 10 }) {
                  Text(item.direction === 'above'
                    ? $r('app.string.alert_desc_above', item.base, `${item.rate}`, item.target)
                    : $r('app.string.alert_desc_below', item.base, `${item.rate}`, item.target))
                    .fontSize(14)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                  Text('✕')
                    .fontSize(14)
                    .fontColor($r('app.color.danger'))
                    .padding(6)
                    .onClick(() => {
                      this.removeAlert(index);
                    })
                }
                .width('100%')
                .padding({ left: 16, right: 10, top: 10, bottom: 10 })
                .borderRadius(14)
                .backgroundColor($r('app.color.glass_fill_weak'))
              }, (item: AlertItem, index: number) => `${item.base}-${item.target}-${item.rate}-${index}`)

              Row() {
                Text($r('app.string.alert_add'))
                  .fontSize(14)
                  .fontColor($r('app.color.accent'))
                Blank()
                Text('›')
                  .fontSize(16)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(14)
              .backgroundColor($r('app.color.glass_fill_weak'))
              .onClick(() => {
                this.showAlertSheet = true;
              })
            }
            .padding(14)
            .alignItems(HorizontalAlign.Start)
          }

          // 汇率刷新
          GlassCard({ radius: 22 }) {
            Column({ space: 8 }) {
              Text($r('app.string.data_refresh'))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Row({ space: 10 }) {
                Column({ space: 2 }) {
                  Text($r('app.string.auto_refresh'))
                    .fontSize(15)
                    .fontColor($r('app.color.text_primary'))
                  Text($r('app.string.auto_refresh_desc'))
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Toggle({ type: ToggleType.Switch, isOn: this.autoRefresh })
                  .selectedColor($r('app.color.accent'))
                  .onChange((on: boolean) => {
                    this.autoRefresh = on;
                    const ctx = getContext(this) as common.UIAbilityContext;
                    SettingsService.putBoolean(ctx, PrefKeys.AUTO_REFRESH, on);
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(14)
              .backgroundColor($r('app.color.glass_fill_weak'))

              Text($r('app.string.refresh_interval'))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
                .margin({ top: 4 })

              ForEach(REFRESH_OPTIONS, (min: number) => {
                this.IntervalRow(min)
              }, (min: number) => `${min}`)

              Row({ space: 10 }) {
                Column({ space: 2 }) {
                  Text($r('app.string.last_updated'))
                    .fontSize(15)
                    .fontColor($r('app.color.text_primary'))
                  Text(formatUpdateTime(this.rateTs))
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Button() {
                  Text(this.refreshing ? $r('app.string.updating') : $r('app.string.refresh_now'))
                    .fontSize(13)
                    .fontColor($r('app.color.text_on_accent'))
                }
                .height(34)
                .backgroundColor($r('app.color.accent'))
                .borderRadius(17)
                .enabled(!this.refreshing)
                .onClick(async () => {
                  const ok = await RateService.refresh(getContext(this) as common.UIAbilityContext);
                  if (!ok) {
                    promptAction.showToast({ message: $r('app.string.update_failed') });
                  }
                })
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(14)
              .backgroundColor($r('app.color.glass_fill_weak'))
            }
            .padding(14)
            .alignItems(HorizontalAlign.Start)
          }

          // 数据来源
          GlassCard({ radius: 22 }) {
            Column({ space: 6 }) {
              Text($r('app.string.data_source'))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              Text($r('app.string.data_source_desc'))
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .lineHeight(18)
                .width('100%')
              if (this.rateSource) {
                Text(`当前源：${this.rateSource}`)
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
                  .width('100%')
                Text('备用源署名：Rates By Exchange Rate API (exchangerate-api.com)')
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
                  .width('100%')
              }
            }
            .padding(14)
            .alignItems(HorizontalAlign.Start)
          }

          // 关于
          GlassCard({ radius: 22 }) {
            Column({ space: 8 }) {
              Text($r('app.string.about'))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Row({ space: 10 }) {
                Text($r('app.string.privacy_policy'))
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Text('›')
                  .fontSize(16)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(14)
              .backgroundColor($r('app.color.glass_fill_weak'))
              .onClick(() => {
                this.openLegal('privacy');
              })

              Row({ space: 10 }) {
                Text($r('app.string.user_agreement'))
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Text('›')
                  .fontSize(16)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(14)
              .backgroundColor($r('app.color.glass_fill_weak'))
              .onClick(() => {
                this.openLegal('agreement');
              })

              Row({ space: 10 }) {
                Text($r('app.string.contact_support'))
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Text(SUPPORT_EMAIL)
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(14)
              .backgroundColor($r('app.color.glass_fill_weak'))
              .onClick(() => {
                this.copySupportEmail();
              })

              Row({ space: 10 }) {
                Text($r('app.string.version'))
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Text(APP_VERSION)
                  .fontSize(15)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(14)
              .backgroundColor($r('app.color.glass_fill_weak'))
            }
            .padding(14)
            .alignItems(HorizontalAlign.Start)
          }
        }
        .padding({ left: 16, right: 16, bottom: 12 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.showAlertSheet, this.AlertSheet(), {
      height: 420,
      showClose: true,
      dragBar: true,
      title: { title: $r('app.string.alert_add') },
    })
    .bindSheet($$this.showLegal, this.LegalSheet(), {
      height: 620,
      showClose: true,
      dragBar: true,
      title: {
        title: this.legalKind === 'privacy' ? $r('app.string.privacy_policy') : $r('app.string.user_agreement'),
      },
    })
  }
}
