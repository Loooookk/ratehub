import { SkinPalette } from '../common/SkinPalette';
import { common } from '@kit.AbilityKit';
import { SettingsService } from '../services/SettingsService';
import { CURRENCIES, CurrencyDef, getCurrency } from '../model/Currency';
import { PrefKeys } from '../common/Constants';
import { leftColumn, useColumns, useShortHeader } from '../model/Viewport';

@Component
export struct CurrencyTab {
  @StorageLink('app_skin') skin: string = 'default';
  @StorageLink('app_selected_currencies') selected: string[] = [];
  @StorageLink('app_base_currency') base: string = 'USD';
  @StorageLink('app_use_english') useEnglish: boolean = false;
  @State keyword: string = '';
  @State paneWidth: number = 360;
  @State paneHeight: number = 680;
  private scroller: Scroller = new Scroller();

  private toggle(code: string): void {
    if (code === this.base || !getCurrency(code)) {
      return;
    }
    if (this.selected.includes(code)) {
      if (this.selected.length <= 2) {
        return;
      }
      this.selected = this.selected.filter((c: string) => c !== code);
    } else {
      this.selected = [...this.selected, code];
    }
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const json = JSON.stringify(this.selected);
    SettingsService.putString(ctx, PrefKeys.SELECTED, json);
  }

  private matches(): CurrencyDef[] {
    const k = this.keyword.trim().toLowerCase();
    return CURRENCIES.filter((c: CurrencyDef) => c.code.toLowerCase().includes(k) ||
      c.zh.includes(k) || c.en.toLowerCase().includes(k));
  }

  private selectedDefs(): CurrencyDef[] {
    const defs: CurrencyDef[] = [];
    for (const code of this.selected) {
      const c = getCurrency(code);
      if (c) {
        defs.push(c);
      }
    }
    return defs;
  }

  private headingText(section: string): Resource {
    if (section === 'selected') {
      return $r('app.string.cv_selected', this.selected.length);
    }
    if (section === 'all') {
      return this.keyword.trim().length > 0 ? $r('app.string.cv_search_results') : $r('app.string.cv_all');
    }
    return this.selected.length < CURRENCIES.length ? $r('app.string.cv_others') : $r('app.string.cv_all_added');
  }

  @Builder
  heading(section: string) {
    Text(this.headingText(section))
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor(SkinPalette.textSecondary(this.skin))
      .width('100%')
      .padding({ left: 4, top: 10, bottom: 4 })
  }

  @Builder
  entry(c: CurrencyDef) {
    Row({ space: 10 }) {
      Text(c.symbol)
        .fontWeight(FontWeight.Medium)
        .width(42)
        .height(42)
        .maxLines(1)
        .maxFontSize(20)
        .minFontSize(11)
        .fontColor(SkinPalette.accent(this.skin))
        .textAlign(TextAlign.Center)
        .backgroundColor(SkinPalette.accentSoft(this.skin))
        .borderRadius(21)
      Column({ space: 3 }) {
        Text(c.code)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(SkinPalette.textPrimary(this.skin))
        Text(this.useEnglish ? c.en : c.zh)
          .fontSize(13)
          .fontColor(SkinPalette.textSecondary(this.skin))
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      if (c.code === this.base) {
        Text($r('app.string.cv_locked'))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(SkinPalette.textSecondary(this.skin))
          .padding({ left: 12, right: 12 })
      } else {
        Button() {
          Text(this.selected.includes(c.code) ? $r('app.string.cv_remove') : $r('app.string.cv_include'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.selected.includes(c.code) ? SkinPalette.textSecondary(this.skin) : SkinPalette.accent(this.skin))
        }
        .constraintSize({ minHeight: 44, minWidth: 64, maxWidth: '40%' })
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .backgroundColor(this.selected.includes(c.code) ? $r('app.color.glass_fill_weak') : SkinPalette.accentSoft(this.skin))
        .enabled(this.selected.length > 2 || !this.selected.includes(c.code))
        .onClick(() => { this.toggle(c.code); })
      }
    }
    .width('100%')
    .padding({ left: 12, right: 10, top: 10, bottom: 10 })
    .borderRadius(18)
    .backgroundColor(SkinPalette.glassFill(this.skin))
  }

  @Builder
  minimumNotice() {
    if (this.selected.length <= 2) {
      ListItem() {
        Text($r('app.string.cv_min'))
          .fontSize(13)
          .fontColor(SkinPalette.textSecondary(this.skin))
          .padding(4)
      }
    }
  }

  @Builder
  selection() {
    ListItem() {
      this.heading('selected')
    }
    ForEach(this.selectedDefs(), (c: CurrencyDef) => {
      ListItem() {
        this.entry(c)
      }
    }, (c: CurrencyDef) => c.code)
    ListItem() {
      Text($r('app.string.cv_base_hint'))
        .fontSize(12)
        .fontColor(SkinPalette.textSecondary(this.skin))
        .padding({ left: 4, right: 4 })
    }
  }

  @Builder
  catalog() {
    List({ space: 8, scroller: this.scroller }) {
      if (!useColumns(this.paneWidth)) {
        this.minimumNotice()
      }
      if (this.keyword.trim().length > 0 || useColumns(this.paneWidth)) {
        ListItem() {
          this.heading('all')
        }
        ForEach(this.matches(), (c: CurrencyDef) => {
          ListItem() {
            this.entry(c)
          }
        }, (c: CurrencyDef) => c.code)
        if (this.matches().length === 0) {
          ListItem() {
            Text($r('app.string.cv_no_matches'))
              .fontSize(15)
              .fontColor(SkinPalette.textSecondary(this.skin))
              .textAlign(TextAlign.Center)
              .padding(24)
              .width('100%')
          }
        }
      } else {
        this.selection()
        ListItem() {
          this.heading('others')
        }
        ForEach(CURRENCIES.filter((c: CurrencyDef) => !this.selected.includes(c.code)), (c: CurrencyDef) => {
          ListItem() {
            this.entry(c)
          }
        }, (c: CurrencyDef) => c.code)
      }
    }
    .height('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Auto)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  title() {
    Text($r('app.string.cv_currencies'))
      .fontSize(useShortHeader(this.paneHeight) ? 19 : 24)
      .fontWeight(FontWeight.Bold)
      .fontColor(SkinPalette.textPrimary(this.skin))
      .width(useColumns(this.paneWidth) ? leftColumn(this.paneWidth) - 8 : '100%')
      .padding({ left: 4 })
  }

  build() {
    Column({ space: useShortHeader(this.paneHeight) ? 4 : 10 }) {
      if (!useColumns(this.paneWidth) && !useShortHeader(this.paneHeight)) {
        this.title()
      }
      Row() {
        if (useColumns(this.paneWidth)) {
          this.title()
        }
        Search({ value: this.keyword, placeholder: $r('app.string.cv_search') })
          .fontColor(SkinPalette.textPrimary(this.skin))
          .placeholderColor(SkinPalette.textSecondary(this.skin))
          .backgroundColor(SkinPalette.glassFillStrong(this.skin))
          .layoutWeight(1)
          .height(useShortHeader(this.paneHeight) ? 44 : 48)
          .onChange((v: string) => {
            this.keyword = v;
            this.scroller.scrollEdge(Edge.Top);
          })
      }
      .width('100%')

      Row({ space: 16 }) {
        if (useColumns(this.paneWidth)) {
          List({ space: 8 }) {
            this.minimumNotice()
            this.selection()
          }
          .width(leftColumn(this.paneWidth) - 24)
          .height('100%')
          .scrollBar(BarState.Auto)
        }
        this.catalog()
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, bottom: 8, top: useShortHeader(this.paneHeight) ? 4 : 14 })
    .onAreaChange((_old: Area, area: Area) => {
      if (Number(area.width) > 0 && Number(area.height) > 0) {
        this.paneWidth = Number(area.width);
        this.paneHeight = Number(area.height);
      }
    })
  }
}
