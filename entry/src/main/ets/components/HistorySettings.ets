import { SkinPalette } from '../common/SkinPalette';
import { common } from '@kit.AbilityKit';
import { HistoryItem, HistoryPage, HistoryQuote, HistoryService } from '../services/HistoryService';

function stamp(ms: number): string {
  const date = new Date(ms);
  const two = (v: number): string => v.toString().padStart(2, '0');
  return date.getFullYear() + '-' + two(date.getMonth() + 1) + '-' + two(date.getDate()) + ' ' +
    two(date.getHours()) + ':' + two(date.getMinutes()) + ':' + two(date.getSeconds());
}

@Component
export struct HistorySettings {
  @StorageLink('app_skin') skin: string = 'default';
  @StorageLink('app_history_revision') @Watch('reload') revision: number = 0;
  @State view: HistoryPage = new HistoryPage();
  @State showing: boolean = false;
  @State expanded: string = '';
  @State confirming: string = '';
  @State busy: boolean = false;
  @State failed: boolean = false;

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  aboutToAppear(): void {
    this.showing = false;
    this.failed = false;
    this.go(0);
  }

  aboutToDisappear(): void {
    this.view = new HistoryPage();
  }

  private reload(): void {
    this.go(this.view.page);
  }

  private go(page: number): void {
    this.confirming = '';
    this.expanded = '';
    this.view = HistoryService.page(this.context(), page);
    if (this.view.count === 0) {
      this.showing = false;
    }
  }

  private async change(action: string): Promise<void> {
    if (this.busy) {
      return;
    }
    const ctx = this.context();
    this.busy = true;
    this.failed = false;
    try {
      let ok = false;
      if (action === 'toggle') {
        ok = await HistoryService.setEnabled(ctx, !this.view.enabled);
      } else if (action === 'clear' && this.confirming === 'clear') {
        ok = await HistoryService.clear(ctx);
      } else if (action === 'remove' && this.expanded && this.confirming === this.expanded) {
        ok = await HistoryService.remove(ctx, this.expanded);
      }
      this.failed = !ok;
      this.reload();
    } catch {
      this.failed = true;
    } finally {
      this.busy = false;
    }
  }

  @Builder
  confirm(all: boolean) {
    Column({ space: 8 }) {
      Text(all ? $r('app.string.history_confirm') : $r('app.string.history_remove_confirm'))
        .width('100%').fontSize(14).fontColor(SkinPalette.textPrimary(this.skin))
      Row({ space: 8 }) {
        Button($r('app.string.history_cancel')).height(44).layoutWeight(1)
          .backgroundColor(SkinPalette.keyBg(this.skin)).fontColor(SkinPalette.accent(this.skin))
          .onClick(() => { this.confirming = ''; })
        Button($r('app.string.history_delete')).height(44).layoutWeight(1)
          .backgroundColor(SkinPalette.keyBg(this.skin)).fontColor($r('app.color.danger'))
          .onClick(() => { this.change(all ? 'clear' : 'remove'); })
      }.width('100%')
    }.width('100%')
  }

  @Builder
  entryRow(item: HistoryItem) {
    Column({ space: 6 }) {
      Text(stamp(item.time)).fontSize(13).width('100%').fontColor(SkinPalette.textSecondary(this.skin))
      Text(item.base + '  ' + item.input).fontSize(18).fontWeight(FontWeight.Bold)
        .width('100%').fontColor(SkinPalette.textPrimary(this.skin)).wordBreak(WordBreak.BREAK_ALL)
      if (this.expanded !== item.id) {
        Text(item.quotes[0].code + '  ' + item.quotes[0].result).fontSize(16)
          .width('100%').fontColor(SkinPalette.textPrimary(this.skin)).wordBreak(WordBreak.BREAK_ALL)
      }
      Button(this.expanded === item.id ? $r('app.string.history_less') : $r('app.string.history_more'))
        .height(44).width('100%').fontSize(14)
        .backgroundColor(SkinPalette.accentSoft(this.skin)).fontColor(SkinPalette.accent(this.skin))
        .onClick(() => {
          this.expanded = this.expanded === item.id ? '' : item.id;
          this.confirming = '';
        })
      if (this.expanded === item.id) {
        Text($r('app.string.history_fetched', stamp(item.fetched)))
          .width('100%').fontSize(13).fontColor(SkinPalette.textSecondary(this.skin))
        if (item.source.startsWith('cache:')) {
          Text($r('app.string.history_cache')).fontSize(13).width('100%').fontColor(SkinPalette.textSecondary(this.skin))
        }
        ForEach(item.quotes, (q: HistoryQuote) => {
          Column({ space: 2 }) {
            Text(q.code + '  ' + q.result).width('100%').fontSize(16).fontWeight(FontWeight.Medium)
              .wordBreak(WordBreak.BREAK_ALL).fontColor(SkinPalette.textPrimary(this.skin))
            Text($r('app.string.history_date', q.date))
              .width('100%').fontSize(13).fontColor(SkinPalette.textSecondary(this.skin))
          }.padding({ top: 4, bottom: 4 }).width('100%')
        }, (q: HistoryQuote) => q.code)
      }
      if (item.source.includes('open.er-api.com')) {
        Hyperlink('https://www.exchangerate-api.com', 'Rates By Exchange Rate API')
          .color(SkinPalette.accent(this.skin)).width('100%').padding({ top: 6, bottom: 6 })
      } else {
        Text('Frankfurter').width('100%').fontSize(13).fontColor(SkinPalette.textSecondary(this.skin))
      }
      if (this.expanded === item.id) {
        if (this.confirming === item.id) {
          this.confirm(false)
        } else {
          Button($r('app.string.history_remove')).width('100%').height(44).fontSize(14)
            .backgroundColor(Color.Transparent).fontColor($r('app.color.danger'))
            .onClick(() => { this.confirming = item.id; })
        }
      }
    }.width('100%').padding(12).borderRadius(16).backgroundColor(SkinPalette.glassFill(this.skin))
  }

  @Builder
  records() {
    Button(this.showing ? $r('app.string.history_close') :
      $r('app.string.history_open', this.view.count.toString()))
      .width('100%').height(44).fontSize(15)
      .backgroundColor(SkinPalette.accentSoft(this.skin)).fontColor(SkinPalette.accent(this.skin))
      .onClick(() => {
        this.showing = !this.showing;
        this.go(0);
      })
    if (this.showing) {
      ForEach(this.view.items, (item: HistoryItem) => {
        this.entryRow(item)
      }, (item: HistoryItem) => item.id + '-' + item.time)
      if (this.view.pages > 1) {
        Text((this.view.page + 1) + ' / ' + this.view.pages)
          .fontSize(14).fontColor(SkinPalette.textSecondary(this.skin))
        Row({ space: 8 }) {
          Button($r('app.string.history_prev')).height(44).layoutWeight(1).fontSize(14)
            .backgroundColor(SkinPalette.keyBg(this.skin)).fontColor(SkinPalette.accent(this.skin))
            .enabled(this.view.page > 0)
            .onClick(() => { this.go(this.view.page - 1); })
          Button($r('app.string.history_next')).height(44).layoutWeight(1).fontSize(14)
            .backgroundColor(SkinPalette.keyBg(this.skin)).fontColor(SkinPalette.accent(this.skin))
            .enabled(this.view.page + 1 < this.view.pages)
            .onClick(() => { this.go(this.view.page + 1); })
        }.width('100%')
      }
    }
  }

  build() {
    Column({ space: 10 }) {
      Text($r('app.string.history_title')).width('100%').fontSize(16).fontWeight(FontWeight.Bold)
        .fontColor(SkinPalette.accent(this.skin))
      Text($r('app.string.history_intro'))
        .fontSize(14).width('100%').fontColor(SkinPalette.textSecondary(this.skin))
      Button(this.view.enabled ? $r('app.string.history_disable') : $r('app.string.history_enable'))
        .width('100%').height(46).fontSize(15)
        .backgroundColor(this.view.enabled ? SkinPalette.keyBg(this.skin) : SkinPalette.actionBg(this.skin))
        .fontColor(this.view.enabled ? SkinPalette.accent(this.skin) : $r('app.color.text_on_accent'))
        .onClick(() => { this.change('toggle'); })
      if (this.view.enabled) {
        Text($r('app.string.history_note')).fontSize(13).width('100%').fontColor(SkinPalette.textSecondary(this.skin))
        Text($r('app.string.history_off')).fontSize(13).width('100%').fontColor(SkinPalette.textSecondary(this.skin))
      }
      if (this.view.count > 0) {
        this.records()
      } else if (this.view.enabled && !this.view.damaged) {
        Text($r('app.string.history_empty')).fontSize(14).fontColor(SkinPalette.textSecondary(this.skin))
      }
      if (this.confirming === 'clear') {
        this.confirm(true)
      } else if (this.view.count > 0 || this.view.damaged) {
        Button($r('app.string.history_clear')).width('100%').height(44).fontSize(14)
          .backgroundColor(Color.Transparent).fontColor($r('app.color.danger'))
          .onClick(() => { this.confirming = 'clear'; })
      }
      if (this.failed || this.view.damaged) {
        Text($r('app.string.history_error')).fontSize(14).width('100%').fontColor($r('app.color.danger'))
      }
    }.width('100%').enabled(!this.busy)
  }
}
