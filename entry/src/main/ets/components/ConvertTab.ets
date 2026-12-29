import { SkinPalette } from '../common/SkinPalette';
import { common } from '@kit.AbilityKit';
import { GlassCard } from './GlassCard';
import { ChartCard } from './ChartCard';
import { SettingsService } from '../services/SettingsService';
import { HistoryService } from '../services/HistoryService';
import { RateService } from '../services/RateService';
import { NetworkPolicy } from '../services/NetworkPolicy';
import { getCurrency, formatRate, formatUpdateTime, isValidAmountInput } from '../model/Currency';
import { pastedAmount } from '../model/Amount';
import { leftColumn, resultAnchor, useColumns, useShortHeader } from '../model/Viewport';
import { PrefKeys } from '../common/Constants';

@Component
export struct ConvertTab {
  @StorageLink('app_skin') skin: string = 'default';
  tabController: TabsController = new TabsController();
  @StorageLink('app_base_currency') base: string = 'USD';
  @StorageLink('app_selected_currencies') selected: string[] = [];
  @StorageLink('app_rates_json') ratesJson: string = '{}';
  @StorageLink('app_rate_dates') datesJson: string = '{}';
  @StorageLink('app_rate_ts') rateTs: number = 0;
  @StorageLink('app_rate_source') rateSource: string = '';
  @StorageLink('app_refreshing') refreshing: boolean = false;
  @StorageLink('app_refresh_failed') refreshFailed: boolean = false;
  @StorageLink('app_use_english') useEnglish: boolean = false;
  @StorageLink('app_network_allowed') networkAllowed: boolean = false;
  @StorageLink('app_amount') amount: string = '1';
  @StorageLink('app_converter_sheet') showSheet: boolean = false;
  @State paneWidth: number = 360;
  @State paneHeight: number = 680;
  @State pasteFailed: boolean = false;
  @State pulling: boolean = false;
  private historyTimer: number = -1;
  @State chartDays: number = 30;
  @State chartTarget: string = '';
  @State chartDates: string[] = [];
  @State chartValues: number[] = [];
  @State chartLoading: boolean = false;
  private requestId: number = 0;
  private lastRates: string = '';
  private rates: Record<string, number> = {};
  private lastDates: string = '';
  private dates: Record<string, string> = {};
  private resultScroller: Scroller = new Scroller();
  private firstRow: number = 0;
  private anchor: number = -1;
  private inputController: TextInputController = new TextInputController();

  private resized(width: number, height: number): void {
    if (width <= 0 || height <= 0 || !Number.isFinite(width) || !Number.isFinite(height)) {
      return;
    }
    const wasWide = useColumns(this.paneWidth);
    const wide = useColumns(width);
    if (wide !== wasWide && this.rateTs > 0) {
      this.anchor = resultAnchor(this.anchor >= 0 ? this.anchor : this.firstRow, wasWide, wide, this.selected.length);
    }
    this.paneWidth = width;
    this.paneHeight = height;
  }

  private restoreScroll(): void {
    if (this.anchor < 0) {
      return;
    }
    this.firstRow = this.anchor;
    this.anchor = -1;
    this.resultScroller.scrollToIndex(this.firstRow, false, ScrollAlign.START);
  }

  private closeSheet(): void {
    this.requestId++;
    this.showSheet = false;
  }

  aboutToDisappear(): void {
    this.requestId++;
    this.cancelHistory();
  }

  private cancelHistory(): void {
    if (this.historyTimer !== -1) {
      clearTimeout(this.historyTimer);
      this.historyTimer = -1;
    }
  }

  // Only typing and explicit paste can start a history entry. Refresh and navigation never do.
  private edited(value: string): void {
    this.cancelHistory();
    this.amount = value;
    if (!isValidAmountInput(value) || value.endsWith('.') || !(Number(value) > 0)) {
      return;
    }
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!HistoryService.enabled(ctx)) {
      return;
    }
    const token = HistoryService.token();
    const base = this.base;
    this.historyTimer = setTimeout(() => {
      this.historyTimer = -1;
      if (this.amount !== value || this.base !== base) {
        return;
      }
      const source = (!this.networkAllowed || this.refreshFailed) && !this.rateSource.startsWith('cache:') ?
        'cache:' + this.rateSource : this.rateSource;
      HistoryService.record(ctx, token, value, base, this.selected.slice(), this.ratesJson,
        this.datesJson, source, this.rateTs);
    }, 1000);
  }

  private async requestUpdate(): Promise<void> {
    try {
      if (this.refreshing || !NetworkPolicy.ensureAllowed()) {
        return;
      }
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const ok = await RateService.refresh(ctx);
      if (this.networkAllowed) {
        this.refreshFailed = !ok;
      }
    } catch (e) {
      this.refreshFailed = true;
    } finally {
      this.pulling = false;
    }
  }

  // Parse once per snapshot, not for every currency on every keystroke.
  private currentRates(): Record<string, number> {
    if (this.lastRates !== this.ratesJson) {
      this.lastRates = this.ratesJson;
      try {
        this.rates = (JSON.parse(this.lastRates) as Record<string, number>) ?? {};
      } catch (e) {
        this.rates = {};
      }
    }
    return this.rates;
  }

  private quoteDate(code: string): string {
    if (this.lastDates !== this.datesJson) {
      this.lastDates = this.datesJson;
      try {
        this.dates = (JSON.parse(this.lastDates) as Record<string, string>) ?? {};
      } catch (e) {
        this.dates = {};
      }
    }
    return RateService.quoteDate(this.base, code, this.dates);
  }

  private result(code: string): string {
    if (!isValidAmountInput(this.amount) || !this.amount || this.amount === '.') {
      return '—';
    }
    const text = RateService.convertText(this.amount, this.base, code, this.currentRates());
    return text === '--' ? '—' : text;
  }

  private rateHint(code: string): ResourceStr {
    const r = RateService.convert(1, this.base, code, this.currentRates());
    if (!isFinite(r) || r <= 0) {
      return $r('app.string.cv_missing');
    }
    return `1 ${this.base} = ${formatRate(r)} ${code}`;
  }

  private currencyName(code: string): string {
    const c = getCurrency(code);
    return c ? (this.useEnglish ? c.en : c.zh) : code;
  }

  private setBase(code: string): void {
    this.showSheet = false;
    if (this.base === code || !this.selected.includes(code)) {
      return;
    }
    this.requestId++;
    this.cancelHistory();
    this.base = code;
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    SettingsService.putString(ctx, PrefKeys.BASE, code);
  }

  private async openChart(code: string, days: number = 30): Promise<void> {
    if (!code || code === this.base || !NetworkPolicy.ensureAllowed()) {
      return;
    }
    this.inputController.stopEditing();
    const id = ++this.requestId;
    const base = this.base;
    this.chartDays = days === 90 ? 90 : 30;
    this.chartTarget = code;
    this.chartDates = [];
    this.chartValues = [];
    this.chartLoading = true;
    this.showSheet = true;
    try {
      const data = await RateService.fetchHistory(base, [code], this.chartDays);
      if (id !== this.requestId || !this.showSheet || base !== this.base || !this.networkAllowed) {
        return;
      }
      if (data && data.series[code] && data.dates.length === data.series[code].length && data.dates.length >= 2) {
        this.chartDates = data.dates;
        this.chartValues = data.series[code];
      }
    } catch (e) {
      // An empty series gives the user a retry action without exposing network details.
    } finally {
      if (id === this.requestId) {
        this.chartLoading = false;
      }
    }
  }

  @Builder
  symbol(code: string) {
    Text(getCurrency(code || this.base)?.symbol ?? code)
      .fontWeight(FontWeight.Medium)
      .width(40)
      .height(40)
      .maxLines(1)
      .maxFontSize(20)
      .minFontSize(11)
      .fontColor(SkinPalette.accent(this.skin))
      .textAlign(TextAlign.Center)
      .backgroundColor(SkinPalette.accentSoft(this.skin))
      .borderRadius(this.skin === 'celadon' ? 11 : 20)
      .border({ width: this.skin === 'glass' ? 1 : 0, color: SkinPalette.glassBorder(this.skin) })
  }

  @Builder
  basePicker() {
    List({ space: 8 }) {
      ForEach(this.selected, (code: string) => {
        ListItem() {
          Row({ space: 12 }) {
            this.symbol(code)
            Column({ space: 2 }) {
              Text(code)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor(SkinPalette.textPrimary(this.skin))
              Text(this.currencyName(code))
                .fontSize(13)
                .fontColor(SkinPalette.textSecondary(this.skin))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            if (code === this.base) {
              Text('✓')
                .fontSize(18)
                .fontColor(SkinPalette.accent(this.skin))
            }
          }
          .width('100%')
          .padding(12)
          .borderRadius(16)
          .backgroundColor(code === this.base ? SkinPalette.accentSoft(this.skin) : SkinPalette.glassFill(this.skin))
        }
        .onClick(() => { this.setBase(code); })
      }, (code: string) => code)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder
  chartRange(days: number) {
    Button(days.toString() + (this.useEnglish ? ' days' : ' 天'))
      .layoutWeight(1)
      .height(44)
      .fontSize(15)
      .fontWeight(this.chartDays === days ? FontWeight.Bold : FontWeight.Medium)
      .backgroundColor(this.chartDays === days ? SkinPalette.actionBg(this.skin) : SkinPalette.keyBg(this.skin))
      .fontColor(this.chartDays === days ? $r('app.color.text_on_accent') : SkinPalette.textPrimary(this.skin))
      .accessibilityText(days.toString() + (this.useEnglish ? ' days' : ' 天') +
        (this.chartDays === days ? (this.useEnglish ? ', selected' : '，已选中') : ''))
      .onClick(() => {
        if (days !== this.chartDays) {
          this.openChart(this.chartTarget, days);
        }
      })
  }

  @Builder
  details() {
    Column({ space: useShortHeader(this.paneHeight) ? 4 : 12 }) {
      Row({ space: 8 }) {
        Text(this.chartTarget ? (this.chartDays === 90 ?
          (this.useEnglish ? '90-day trend' : '近 90 天走势') : $r('app.string.cv_chart_title')) : $r('app.string.cv_choose_base'))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(SkinPalette.textPrimary(this.skin))
          .layoutWeight(1)
        Button($r('app.string.cv_close'))
          .height(44)
          .fontSize(14)
          .backgroundColor(SkinPalette.accentSoft(this.skin))
          .fontColor(SkinPalette.accent(this.skin))
          .defaultFocus(true)
          .onClick(() => { this.closeSheet(); })
      }
      .width('100%')
      if (!this.chartTarget) {
        this.basePicker()
      } else {
        Scroll() {
          Column({ space: 12 }) {
            Row({ space: 8 }) {
              this.chartRange(30)
              this.chartRange(90)
            }.width('100%')
            if (this.chartLoading) {
              LoadingProgress().width(36).height(36).color(SkinPalette.accent(this.skin))
              Text($r('app.string.cv_chart_loading'))
                .fontSize(15)
                .fontColor(SkinPalette.textSecondary(this.skin))
            } else if (this.chartValues.length >= 2) {
              ChartCard({
                title: `${this.base} / ${this.chartTarget}`,
                dates: this.chartDates,
                values: this.chartValues,
                viewHeight: this.paneHeight
              })
            } else {
              Text($r('app.string.cv_chart_error'))
                .fontSize(15)
                .fontColor(SkinPalette.textSecondary(this.skin))
              Button($r('app.string.cv_retry'))
                .backgroundColor(SkinPalette.actionBg(this.skin))
                .fontColor($r('app.color.text_on_accent'))
                .onClick(() => { this.openChart(this.chartTarget, this.chartDays); })
            }
          }
          .width('100%')
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .constraintSize({ maxWidth: 640, maxHeight: 620 })
    .height(useShortHeader(this.paneHeight) ? '100%' : '86%')
    .padding({ left: 16, right: 16, top: 8, bottom: 10 })
    .borderRadius(22)
    .backgroundColor(SkinPalette.panel(this.skin))
  }

  @Builder
  header() {
    Row({ space: 8 }) {
      Column({ space: 4 }) {
        Text($r('app.string.cv_title'))
          .fontSize(useShortHeader(this.paneHeight) ? 18 : 24)
          .fontWeight(FontWeight.Bold)
          .fontColor(SkinPalette.textPrimary(this.skin))
        if (this.rateTs > 0) {
          Text(this.rateSource.startsWith('cache:') || this.refreshFailed || !this.networkAllowed ?
            $r('app.string.cv_cached', formatUpdateTime(this.rateTs)) :
            $r('app.string.cv_fetched', formatUpdateTime(this.rateTs)))
            .fontSize(12)
            .fontColor(SkinPalette.textSecondary(this.skin))
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button() {
        Row({ space: 6 }) {
          if (this.refreshing) {
            LoadingProgress().height(18).width(18).color(SkinPalette.accent(this.skin))
          } else {
            Text('↻').fontSize(20).fontColor(SkinPalette.accent(this.skin))
          }
          Text(this.refreshing ? $r('app.string.cv_updating') : $r('app.string.cv_refresh'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(SkinPalette.accent(this.skin))
        }
      }
      .constraintSize({ minHeight: 44 })
      .padding({ left: 14, right: 14, top: 6, bottom: 6 })
      .backgroundColor(SkinPalette.accentSoft(this.skin))
      .enabled(!this.refreshing)
      .onClick(() => { this.requestUpdate(); })
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: useShortHeader(this.paneHeight) ? 2 : 12,
      bottom: useShortHeader(this.paneHeight) ? 4 : 12 })
  }

  @Builder
  amountCard() {
    GlassCard({ radius: 26, strong: true }) {
      Column({ space: useShortHeader(this.paneHeight) ? 3 : 6 }) {
        Row({ space: 10 }) {
          this.symbol('')
          Column({ space: 2 }) {
            Text(this.base)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(SkinPalette.textPrimary(this.skin))
            Text(this.currencyName(this.base))
              .fontSize(13)
              .fontColor(SkinPalette.textSecondary(this.skin))
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Text($r('app.string.cv_base'))
            .fontSize(13)
            .fontColor(SkinPalette.textSecondary(this.skin))
          Text('⌄')
            .fontSize(20)
            .fontColor(SkinPalette.accent(this.skin))
        }
        .width('100%')
        .constraintSize({ minHeight: 48 })
        .onClick(() => {
          this.inputController.stopEditing();
          this.requestId++;
          this.chartTarget = '';
          this.showSheet = true;
        })

        TextInput({ text: this.amount, placeholder: $r('app.string.cv_amount'), controller: this.inputController })
          .type(InputType.NUMBER_DECIMAL)
          .height(useShortHeader(this.paneHeight) ? 48 : 62)
          .maxFontSize(useShortHeader(this.paneHeight) ? 32 : 40)
          .minFontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor(SkinPalette.textPrimary(this.skin))
          .placeholderColor(SkinPalette.textSecondary(this.skin))
          .caretColor(SkinPalette.accent(this.skin))
          .backgroundColor(Color.Transparent)
          .padding({ left: 0, right: 0 })
          .onPaste((value: string, event: PasteEvent) => {
            event.preventDefault?.();
            const digits = pastedAmount(value);
            this.pasteFailed = digits.length === 0;
            if (this.pasteFailed) {
              this.cancelHistory();
            } else {
              this.edited(digits);
            }
          })
          .onChange((value: string) => {
            this.pasteFailed = false;
            if (this.amount !== value) {
              this.edited(value);
            }
          })
        if (this.pasteFailed || !isValidAmountInput(this.amount)) {
          Text(this.pasteFailed ? $r('app.string.cv_paste_error') : $r('app.string.cv_input_error'))
            .fontSize(13)
            .fontColor($r('app.color.danger'))
        }

        Divider().color(SkinPalette.divider(this.skin))
        if (this.rateSource.includes('open.er-api.com')) {
          Hyperlink('https://www.exchangerate-api.com', 'Rates By Exchange Rate API')
            .color(SkinPalette.accent(this.skin))
            .padding({ top: 6, bottom: 4 })
        } else {
          Text(this.rateSource ? $r('app.string.cv_rate_source') : $r('app.string.cv_reference'))
            .fontSize(13)
            .fontColor(SkinPalette.textSecondary(this.skin))
            .padding({ top: 5 })
        }
        if (this.rateTs > 0 && !this.networkAllowed) {
          Text($r('app.string.cv_offline'))
            .fontSize(13)
            .fontColor(SkinPalette.textSecondary(this.skin))
          Button($r('app.string.cv_enable'))
            .backgroundColor(SkinPalette.actionBg(this.skin))
            .fontColor($r('app.color.text_on_accent'))
            .onClick(() => { this.requestUpdate(); })
        } else if (this.rateTs > 0 && this.refreshFailed && !this.refreshing) {
          Text($r('app.string.cv_failed'))
            .fontSize(13)
            .fontColor($r('app.color.danger'))
        }
      }
      .width('100%')
      .padding({ left: this.paneWidth < 350 ? 12 : 18, right: this.paneWidth < 350 ? 12 : 18,
        top: useShortHeader(this.paneHeight) ? 7 : 18, bottom: useShortHeader(this.paneHeight) ? 7 : 18 })
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  emptyRates() {
    Column({ space: 14 }) {
      if (this.refreshing) {
        LoadingProgress().height(32).width(32).color(SkinPalette.accent(this.skin))
        Text($r('app.string.cv_updating'))
          .fontColor(SkinPalette.textSecondary(this.skin))
          .fontSize(15)
      } else {
        Text(this.networkAllowed && this.refreshFailed ?
          $r('app.string.cv_unavailable') : $r('app.string.cv_no_rates'))
          .fontSize(15)
          .textAlign(TextAlign.Center)
          .fontColor(SkinPalette.textSecondary(this.skin))
        Button(this.networkAllowed ? $r('app.string.cv_load') : $r('app.string.cv_connect'))
          .backgroundColor(SkinPalette.actionBg(this.skin))
          .fontColor($r('app.color.text_on_accent'))
          .constraintSize({ minHeight: 44 })
          .onClick(() => { this.requestUpdate(); })
      }
    }
    .padding(18)
    .width('100%')
  }

  @Builder
  convertedAmount(code: string) {
    // Reserve 8 vp per glyph at the minimum size. For unusually long quotes,
    // allow the card to grow so the last digits can never be clipped.
    if (this.result(code).length * 8 <= this.paneWidth - leftColumn(this.paneWidth) -
      (this.paneWidth < 300 ? 34 : 66)) {
      Text(this.result(code))
        .fontWeight(FontWeight.Bold)
        .fontColor(SkinPalette.textPrimary(this.skin))
        .textAlign(TextAlign.End)
        .maxFontSize(22)
        .minFontSize('12vp')
        .maxLines(1)
        .width('100%')
        .wordBreak(WordBreak.BREAK_ALL)
    } else {
      Text(this.result(code))
        .fontWeight(FontWeight.Bold)
        .fontColor(SkinPalette.textPrimary(this.skin))
        .textAlign(TextAlign.End)
        .fontSize(13)
        .width('100%')
        .wordBreak(WordBreak.BREAK_ALL)
    }
  }

  @Builder
  resultRow(code: string) {
    GlassCard({ radius: 20, sheen: false }) {
      Column({ space: 4 }) {
        Column({ space: 6 }) {
          Row({ space: 10 }) {
            this.symbol(code)
            Column({ space: 2 }) {
              Text(code)
                .fontSize(17)
                .fontWeight(FontWeight.Medium)
                .fontColor(SkinPalette.textPrimary(this.skin))
              Text(this.currencyName(code))
                .fontSize(13)
                .fontColor(SkinPalette.textSecondary(this.skin))
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            if (this.result(code).length <= 10) {
              Text(this.result(code))
                .fontWeight(FontWeight.Bold)
                .fontColor(SkinPalette.textPrimary(this.skin))
                .textAlign(TextAlign.End)
                .constraintSize({ maxWidth: '55%' })
                .maxLines(1)
                .maxFontSize(22)
                .minFontSize('12vp')
            }
          }
          .width('100%')
          if (this.result(code).length > 10) {
            this.convertedAmount(code)
          }
        }
        .width('100%')
        .constraintSize({ minHeight: 44 })
        .onClick(() => { this.setBase(code); })

        Row({ space: 6 }) {
          Column({ space: 2 }) {
            Text(this.rateHint(code))
              .fontSize(13)
              .fontColor(SkinPalette.textSecondary(this.skin))
            if (this.quoteDate(code)) {
              Text($r('app.string.cv_quoted', this.quoteDate(code)))
                .fontSize(12)
                .fontColor(SkinPalette.textSecondary(this.skin))
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          .onClick(() => { this.setBase(code); })

          Button() {
            Text($r('app.string.cv_chart'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(SkinPalette.accent(this.skin))
          }
          .accessibilityText($r('app.string.cv_chart_label', code))
          .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          .constraintSize({ minWidth: 60, minHeight: 44 })
          .backgroundColor(SkinPalette.accentSoft(this.skin))
          .onClick(() => { this.openChart(code); })
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: this.paneWidth < 300 ? 8 : 16, right: this.paneWidth < 300 ? 8 : 16, top: 14, bottom: 10 })
    }
  }

  @Builder
  resultHeading() {
    Row({ space: 8 }) {
      Column({ space: 3 }) {
        Text($r('app.string.cv_results'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(SkinPalette.textPrimary(this.skin))
        Text($r('app.string.cv_tap'))
          .fontSize(12)
          .fontColor(SkinPalette.textSecondary(this.skin))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Text($r('app.string.cv_add'))
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(SkinPalette.accent(this.skin))
        .constraintSize({ minHeight: 44 })
        .onClick(() => { this.tabController.changeIndex(1); })
    }
    .width('100%')
    .padding({ left: 4, right: 4, top: 4 })
  }

  @Builder
  wideInput() {
    Scroll() {
      Column({ space: useShortHeader(this.paneHeight) ? 6 : 14 }) {
        this.amountCard()
        Text($r('app.string.cv_fast'))
          .width('100%')
          .padding({ left: 4 })
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(SkinPalette.textSecondary(this.skin))
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.selected, (code: string) => {
            Button(code)
              .fontSize(15)
              .height(44)
              .constraintSize({ minWidth: 72 })
              .fontColor(this.base === code ? $r('app.color.text_on_accent') : SkinPalette.accent(this.skin))
              .backgroundColor(this.base === code ? SkinPalette.actionBg(this.skin) : SkinPalette.glassFillStrong(this.skin))
              .margin({ right: 8, bottom: 8 })
              .onClick(() => { this.setBase(code); })
          }, (code: string) => code)
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 16, right: 8, bottom: 12 })
    }
    .align(Alignment.Top)
    .width(leftColumn(this.paneWidth))
    .height('100%')
    .scrollBar(BarState.Auto)
  }

  @Builder
  converterList() {
    Refresh({ refreshing: $$this.pulling }) {
      List({ space: 10, scroller: this.resultScroller }) {
        if (!useColumns(this.paneWidth)) {
          ListItem() {
            this.amountCard()
          }
        }
        if (this.rateTs <= 0) {
          ListItem() {
            this.emptyRates()
          }
        } else {
          ListItem() {
            this.resultHeading()
          }
          ForEach(this.selected.filter((c: string) => c !== this.base), (code: string) => {
            ListItem() {
              this.resultRow(code)
            }
          }, (code: string) => code)
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: useColumns(this.paneWidth) || this.paneWidth < 300 ? 8 : 16,
        right: this.paneWidth < 300 ? 8 : 16, bottom: 10 })
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
      .onScrollIndex((first: number) => { this.firstRow = first; })
      .onAreaChange(() => { this.restoreScroll(); })
    }
    .height('100%')
    .layoutWeight(1)
    .onRefreshing(() => { this.requestUpdate(); })
  }

  build() {
    Stack() {
      Column() {
        this.header()
        Row() {
          if (useColumns(this.paneWidth)) {
            this.wideInput()
          }
          this.converterList()
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .enabled(!this.showSheet)
      .accessibilityLevel(this.showSheet ? 'no-hide-descendants' : 'auto')

      // Keep controls inside the usable pane, including on API 12 and 13 where
      // native sheets cannot position themselves below a half-folded hinge.
      if (this.showSheet) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#550F172A')
          .onClick(() => { this.closeSheet(); })
        this.details()
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_old: Area, area: Area) => { this.resized(Number(area.width), Number(area.height)); })
  }
}
