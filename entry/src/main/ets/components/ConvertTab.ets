/**
 * 换算页：基准货币 + 金额输入 + 多币种同步换算结果
 */
import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { GlassCard } from './GlassCard';
import { SettingsService } from '../services/SettingsService';
import { RateService, HistoryData } from '../services/RateService';
import { AlertService } from '../services/AlertService';
import { ChartCard } from './ChartCard';
import { getCurrency, formatAmount, formatRate, formatUpdateTime } from '../model/Currency';
import { PrefKeys, DEFAULT_REFRESH_MIN } from '../common/Constants';

@Component
export struct ConvertTab {
  /** 由 Index 传入，用于跳转到币种页 */
  @Prop tabController: TabsController = new TabsController();
  @StorageLink('app_base_currency') base: string = 'USD';
  @StorageLink('app_selected_currencies') selected: string[] = [];
  @StorageLink('app_rates_json') ratesJson: string = '{}';
  @StorageLink('app_rate_ts') rateTs: number = 0;
  @StorageLink('app_refreshing') refreshing: boolean = false;
  @State amount: string = '1';
  @State showBaseSheet: boolean = false;
  @State showChart: boolean = false;
  @State chartTitle: string = '';
  @State chartDates: string[] = [];
  @State chartValues: number[] = [];
  @State chartLoading: boolean = false;
  @State chartError: boolean = false;
  private checkTimer: number = -1;

  aboutToAppear(): void {
    this.startStaleCheck();
  }

  aboutToDisappear(): void {
    if (this.checkTimer >= 0) {
      clearInterval(this.checkTimer);
      this.checkTimer = -1;
    }
  }

  private startStaleCheck(): void {
    this.checkTimer = setInterval(() => {
      this.checkStaleAndRefresh();
    }, 60000);
  }

  private async checkStaleAndRefresh(): Promise<void> {
    const ctx = getContext(this) as common.UIAbilityContext;
    const interval = await SettingsService.getNumber(ctx, PrefKeys.REFRESH_INTERVAL, DEFAULT_REFRESH_MIN);
    const stale = this.rateTs === 0 || (Date.now() - this.rateTs) > interval * 60 * 1000;
    if (stale && !this.refreshing) {
      await RateService.refresh(ctx);
    }
    // 顺带检查到价提醒（应用前台时）
    const triggered = await AlertService.check(ctx, this.parseRates());
    for (let i = 0; i < triggered.length; i++) {
      promptAction.showToast({
        message: `1 ${triggered[i].base} 已达到目标价 ${triggered[i].rate} ${triggered[i].target}`,
      });
    }
  }

  private async doRefresh(): Promise<void> {
    const ok = await RateService.refresh(getContext(this) as common.UIAbilityContext);
    if (!ok) {
      promptAction.showToast({ message: $r('app.string.update_failed') });
    }
  }

  private parseRates(): Record<string, number> {
    try {
      const obj = JSON.parse(this.ratesJson) as Record<string, number>;
      return obj && typeof obj === 'object' ? obj : {};
    } catch (e) {
      return {};
    }
  }

  private currentAmount(): number {
    const v = parseFloat(this.amount);
    return isNaN(v) ? 0 : v;
  }

  private convertTo(code: string): number {
    return RateService.convert(this.currentAmount(), this.base, code, this.parseRates());
  }

  private rateHint(code: string): string {
    const rates = this.parseRates();
    const r = RateService.convert(1, this.base, code, rates);
    if (isNaN(r)) {
      return '';
    }
    return `1 ${this.base} = ${formatRate(r)} ${code}`;
  }

  /** 打开历史走势图（高级功能，当前免费体验期开放；非 ECB 核心货币无历史数据） */
  private async openChart(code: string): Promise<void> {
    const c = getCurrency(code);
    if (!c || !c.core) {
      promptAction.showToast({ message: $r('app.string.chart_unavailable') });
      return;
    }
    this.chartTitle = `${this.base}/${code} · ${c.zh}`;
    this.chartDates = [];
    this.chartValues = [];
    this.chartError = false;
    this.chartLoading = true;
    this.showChart = true;
    const data: HistoryData | null = await RateService.fetchHistory(this.base, [code], 30);
    this.chartLoading = false;
    if (data && data.series[code] && data.series[code].length >= 2) {
      this.chartDates = data.dates;
      this.chartValues = data.series[code];
    } else {
      this.chartError = true;
    }
  }

  private baseName(): string {
    const c = getCurrency(this.base);
    return c ? `${c.flag} ${c.code} · ${c.zh}` : this.base;
  }

  @Builder
  BasePickerSheet() {
    Column() {
      Text($r('app.string.base_currency'))
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 16, bottom: 8 })

      List({ space: 8 }) {
        ForEach(this.selected, (code: string) => {
          ListItem() {
            Row({ space: 12 }) {
              const c = getCurrency(code);
              Text(c ? c.flag : '')
                .fontSize(22)
              Column({ space: 2 }) {
                Text(code)
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text(c ? c.zh : '')
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              if (code === this.base) {
                Text('✓')
                  .fontSize(18)
                  .fontColor($r('app.color.accent'))
              }
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor($r('app.color.glass_fill_weak'))
          }
          .onClick(() => {
            this.base = code;
            this.showBaseSheet = false;
            const ctx = getContext(this) as common.UIAbilityContext;
            SettingsService.putString(ctx, PrefKeys.BASE, code);
          })
        }, (code: string) => code)
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16 })
  }

  @Builder
  ChartSheet() {
    Column({ space: 10 }) {
      if (this.chartLoading) {
        Text($r('app.string.updating'))
          .fontSize(14)
          .fontColor($r('app.color.text_tertiary'))
      } else if (this.chartError || this.chartValues.length < 2) {
        Text($r('app.string.chart_empty'))
          .fontSize(14)
          .fontColor($r('app.color.text_tertiary'))
      } else {
        ChartCard({
          title: this.chartTitle,
          dates: this.chartDates,
          values: this.chartValues,
        })
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 16 })
  }

  build() {
    Column() {
      // 顶部信息行
      Row() {
        Column({ space: 2 }) {
          Text($r('app.string.app_name'))
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Row({ space: 4 }) {
            Text($r('app.string.updated_at'))
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
            Text(formatUpdateTime(this.rateTs))
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Button() {
          Text(this.refreshing ? $r('app.string.updating') : '⟳')
            .fontSize(18)
            .fontColor($r('app.color.accent'))
        }
        .width(36)
        .height(36)
        .backgroundColor($r('app.color.accent_soft'))
        .borderRadius(18)
        .enabled(!this.refreshing)
        .onClick(() => {
          this.doRefresh();
        })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 8 })

      Refresh({ refreshing: this.refreshing }) {
        List({ space: 12 }) {
          // 基准货币 + 金额输入 主玻璃卡
          ListItem() {
            GlassCard({ radius: 28, strong: true }) {
              Column({ space: 14 }) {
                Row({ space: 10 }) {
                  Text(this.baseName())
                    .fontSize(16)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                  Blank()
                  Text('⌄')
                    .fontSize(16)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .width('100%')
                .padding({ left: 18, right: 18, top: 12, bottom: 12 })
                .borderRadius(18)
                .backgroundColor($r('app.color.glass_fill_weak'))
                .onClick(() => {
                  this.showBaseSheet = true;
                })

                TextInput({ text: this.amount, placeholder: $r('app.string.amount_hint') })
                  .fontSize(42)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .placeholderColor($r('app.color.text_tertiary'))
                  .caretColor($r('app.color.accent'))
                  .backgroundColor(Color.Transparent)
                  .padding({ left: 8, right: 8 })
                  .onChange((v: string) => {
                    let s = v.replace(/[^0-9.]/g, '');
                    const parts = s.split('.');
                    if (parts.length > 2) {
                      s = `${parts[0]}.${parts.slice(1).join('')}`;
                    }
                    const dot = s.indexOf('.');
                    if (dot >= 0) {
                      s = `${s.slice(0, dot).slice(0, 10)}.${s.slice(dot + 1).slice(0, 6)}`;
                    } else {
                      s = s.slice(0, 12);
                    }
                    if (s !== this.amount) {
                      this.amount = s;
                    }
                  })

                Text($r('app.string.tap_to_swap'))
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
                  .alignSelf(ItemAlign.End)
              }
              .padding(18)
              .alignItems(HorizontalAlign.Start)
            }
          }

          // 结果列表标题行
          ListItem() {
            Row() {
              Text($r('app.string.selected_count', this.selected.length))
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
              Blank()
              Text($r('app.string.add_currencies'))
                .fontSize(13)
                .fontColor($r('app.color.accent'))
                .onClick(() => {
                  this.tabController.changeIndex(1);
                })
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 6, bottom: 2 })
          }

          // 换算结果行
          ForEach(this.selected.filter((c: string) => c !== this.base), (code: string) => {
            ListItem() {
              GlassCard({ radius: 20, sheen: false }) {
                Row({ space: 12 }) {
                  const c = getCurrency(code);
                  Text(c ? c.flag : '')
                    .fontSize(28)

                  Column({ space: 3 }) {
                    Text(code)
                      .fontSize(16)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                    Text(c ? c.zh : '')
                      .fontSize(12)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text('📈')
                    .fontSize(16)
                    .padding({ left: 6, right: 6, top: 6, bottom: 6 })
                    .onClick(() => {
                      this.openChart(code);
                    })

                  Column({ space: 3 }) {
                    Text(formatAmount(this.convertTo(code)))
                      .fontSize(20)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text(this.rateHint(code))
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .alignItems(HorizontalAlign.End)
                }
                .width('100%')
                .padding(14)
              }
              .onClick(() => {
                if (code !== this.base) {
                  this.base = code;
                  const ctx = getContext(this) as common.UIAbilityContext;
                  SettingsService.putString(ctx, PrefKeys.BASE, code);
                }
              })
            }
          }, (code: string) => code)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 16, right: 16, bottom: 8 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
      .layoutWeight(1)
      .onRefreshing(() => {
        this.doRefresh();
      })
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.showBaseSheet, this.BasePickerSheet(), {
      height: 420,
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.glass_fill_strong'),
    })
    .bindSheet($$this.showChart, this.ChartSheet(), {
      height: 340,
      showClose: true,
      dragBar: true,
      title: { title: this.chartTitle },
    })
  }
}
