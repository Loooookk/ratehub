import { SkinPalette } from '../common/SkinPalette';
import { isValidAmountInput } from '../model/Currency';
import { RateService } from '../services/RateService';
import { formatUpdateTime } from '../model/Currency';

// The upper / left display remains readable while the user edits the other panel.
@Component
export struct FoldSummary {
  @StorageLink('app_skin') skin: string = 'default';
  @StorageLink('app_amount') amount: string = '1';
  @StorageLink('app_base_currency') base: string = 'USD';
  @StorageLink('app_selected_currencies') codes: string[] = [];
  @StorageLink('app_rates_json') raw: string = '{}';
  @StorageLink('app_rate_ts') ts: number = 0;
  @StorageLink('app_rate_source') source: string = '';
  @StorageLink('app_network_allowed') online: boolean = false;

  private amountFor(code: string): string {
    try {
      return RateService.convertText(this.amount, this.base, code, JSON.parse(this.raw) as Record<string, number>);
    } catch {
      return '--';
    }
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Text(this.base + '   ' + (isValidAmountInput(this.amount) && this.amount && this.amount !== '.' ? this.amount : '—'))
          .maxLines(1).minFontSize(13).maxFontSize(29).fontWeight(FontWeight.Bold).fontColor(SkinPalette.accent(this.skin)).width('100%')
          .wordBreak(WordBreak.BREAK_ALL)
        if (this.ts > 0) {
          Text(!this.online || this.source.startsWith('cache:') ? $r('app.string.cv_cached', formatUpdateTime(this.ts)) :
            $r('app.string.cv_fetched', formatUpdateTime(this.ts))).fontSize(13).fontColor(SkinPalette.textSecondary(this.skin))
          if (this.source.includes('open.er-api.com')) {
            Hyperlink('https://www.exchangerate-api.com', 'Rates By Exchange Rate API').color(SkinPalette.accent(this.skin))
          } else {
            Text($r('app.string.cv_rate_source')).fontSize(13).fontColor(SkinPalette.textSecondary(this.skin))
          }
          ForEach(this.codes.filter((code: string) => code !== this.base), (code: string) => {
            Row({ space: 12 }) {
              Text(code).fontSize(18).fontWeight(FontWeight.Medium).fontColor(SkinPalette.textSecondary(this.skin))
              Text(this.amountFor(code)).maxLines(1).minFontSize(11).maxFontSize(23).fontWeight(FontWeight.Bold)
                .fontColor(SkinPalette.textPrimary(this.skin)).layoutWeight(1).textAlign(TextAlign.End)
                .wordBreak(WordBreak.BREAK_ALL)
            }.width('100%').padding(14).backgroundColor(SkinPalette.panel(this.skin)).borderRadius(16)
          }, (code: string) => code)
        } else {
          Text($r('app.string.cv_no_rates')).fontColor(SkinPalette.textSecondary(this.skin))
        }
      }.width('100%').padding(20).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.Top)
  }
}
