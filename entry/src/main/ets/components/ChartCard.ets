import { SkinPalette } from '../common/SkinPalette';
import { formatRate } from '../model/Currency';
import { plotHeight } from '../model/Viewport';

/** Place labels in normal layout so that fonts, dates and small prices fit on narrow screens. */
@Component
export struct ChartCard {
  @StorageLink('app_skin') skin: string = 'default';
  @Prop dates: string[] = [];
  @Prop values: number[] = [];
  @Prop title: string = '';
  @Prop viewHeight: number = 580;
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));

  private draw(): void {
    const ctx = this.ctx;
    const width = ctx.width;
    const height = ctx.height;
    ctx.clearRect(0, 0, width, height);
    const count = this.values.length;
    if (count < 2 || count !== this.dates.length || width <= 24 || height <= 24) {
      return;
    }
    const days = this.dates.map((date: string) => Date.parse(date));
    const timespan = days[count - 1] - days[0];
    if (timespan <= 0 || !isFinite(timespan)) {
      return;
    }
    let min = this.values[0];
    let max = this.values[0];
    for (let i = 0; i < count; i++) {
      if (!isFinite(this.values[i]) || this.values[i] <= 0 || !isFinite(days[i])) {
        return;
      }
      min = Math.min(min, this.values[i]);
      max = Math.max(max, this.values[i]);
    }
    const x = (i: number): number => 8 + (width - 16) * (days[i] - days[0]) / timespan;
    const y = (i: number): number => min === max ? height / 2 :
      12 + (height - 24) * (max - this.values[i]) / (max - min);
    const last = count - 1;
    const line = this.skin === 'glass' ? '#327CDB' : this.skin === 'celadon' ? '#229379' :
      this.skin === 'sunset' ? '#D15473' : '#5D7DF0';
    const channels = this.skin === 'glass' ? '50,124,219' : this.skin === 'celadon' ? '34,147,121' :
      this.skin === 'sunset' ? '209,84,115' : '88,123,241';
    const fill = ctx.createLinearGradient(0, 0, 0, height);
    fill.addColorStop(0, 'rgba(' + channels + ', 0.32)');
    fill.addColorStop(1, 'rgba(' + channels + ', 0.01)');
    ctx.beginPath();
    ctx.moveTo(x(0), y(0));
    for (let i = 1; i < count; i++) {
      ctx.lineTo(x(i), y(i));
    }
    ctx.strokeStyle = line;
    ctx.lineJoin = 'round';
    ctx.lineWidth = 2.5;
    ctx.stroke();
    ctx.lineTo(x(last), height - 2);
    ctx.lineTo(x(0), height - 2);
    ctx.closePath();
    ctx.fillStyle = fill;
    ctx.fill();
    ctx.fillStyle = line;
    ctx.beginPath();
    ctx.arc(x(last), y(last), 4, 0, Math.PI * 2);
    ctx.fill();
  }

  @Builder
  endpoint(index: number, start: boolean) {
    Column({ space: 4 }) {
      Text(this.dates[index])
        .fontSize(13)
        .fontColor(SkinPalette.textSecondary(this.skin))
      Text(formatRate(this.values[index]))
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor(SkinPalette.textPrimary(this.skin))
    }
    .layoutWeight(1)
    .alignItems(start ? HorizontalAlign.Start : HorizontalAlign.End)
  }

  build() {
    Column({ space: 12 }) {
      Text(this.title)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(SkinPalette.textPrimary(this.skin))
      Canvas(this.ctx)
        .width('100%')
        .height(plotHeight(this.viewHeight))
        .onReady(() => { this.draw(); })
        .onAreaChange(() => { this.draw(); })
      if (this.values.length >= 2 && this.dates.length === this.values.length) {
        Row({ space: 8 }) {
          this.endpoint(0, true)
          this.endpoint(this.values.length - 1, false)
        }
        .width('100%')
      }
      Text($r('app.string.cv_chart_source'))
        .fontSize(12)
        .fontColor(SkinPalette.textSecondary(this.skin))
    }
    .width('100%')
    .padding({ top: 6, bottom: 12 })
    .alignItems(HorizontalAlign.Start)
  }
}
