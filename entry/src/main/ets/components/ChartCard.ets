/**
 * 历史汇率走势图卡片（Canvas 折线图）
 * 高级功能 · VIP 框架：当前免费体验期开放
 */
@Component
export struct ChartCard {
  /** 日期标签 */
  @Prop dates: string[] = [];
  /** 汇率序列 */
  @Prop values: number[] = [];
  /** 标题（如 USD/CNY） */
  @Prop title: string = '';
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  private draw(): void {
    const ctx = this.ctx;
    const w = ctx.width;
    const h = ctx.height;
    ctx.clearRect(0, 0, w, h);
    if (!this.values || this.values.length < 2) {
      return;
    }
    const padL = 8;
    const padR = 8;
    const padT = 14;
    const padB = 20;
    const innerW = w - padL - padR;
    const innerH = h - padT - padB;

    let min = this.values[0];
    let max = this.values[0];
    for (let i = 1; i < this.values.length; i++) {
      if (this.values[i] < min) {
        min = this.values[i];
      }
      if (this.values[i] > max) {
        max = this.values[i];
      }
    }
    if (max - min < 1e-9) {
      max = min + 1;
    }
    const span = max - min;
    min -= span * 0.08;
    max += span * 0.08;

    const xAt = (i: number): number => padL + (innerW * i) / (this.values.length - 1);
    const yAt = (v: number): number => padT + innerH * (1 - (v - min) / (max - min));

    // 渐变填充
    const gradient = ctx.createLinearGradient(0, padT, 0, h - padB);
    gradient.addColorStop(0, 'rgba(76, 110, 245, 0.30)');
    gradient.addColorStop(1, 'rgba(76, 110, 245, 0.02)');
    ctx.beginPath();
    ctx.moveTo(xAt(0), yAt(this.values[0]));
    for (let i = 1; i < this.values.length; i++) {
      ctx.lineTo(xAt(i), yAt(this.values[i]));
    }
    ctx.lineTo(xAt(this.values.length - 1), h - padB);
    ctx.lineTo(xAt(0), h - padB);
    ctx.closePath();
    ctx.fillStyle = gradient;
    ctx.fill();

    // 折线
    ctx.beginPath();
    ctx.moveTo(xAt(0), yAt(this.values[0]));
    for (let i = 1; i < this.values.length; i++) {
      ctx.lineTo(xAt(i), yAt(this.values[i]));
    }
    ctx.strokeStyle = '#4C6EF5';
    ctx.lineWidth = 2.5;
    ctx.lineJoin = 'round';
    ctx.stroke();

    // 端点圆点
    ctx.beginPath();
    ctx.arc(xAt(this.values.length - 1), yAt(this.values[this.values.length - 1]), 4, 0, Math.PI * 2);
    ctx.fillStyle = '#4C6EF5';
    ctx.fill();

    // 首尾数值标注
    ctx.font = '11px sans-serif';
    ctx.fillStyle = 'rgba(90, 100, 122, 1)';
    ctx.textAlign = 'left';
    ctx.fillText(this.values[this.values.length - 1].toFixed(4),
      xAt(this.values.length - 1) + 6, yAt(this.values[this.values.length - 1]) + 4);
    ctx.textAlign = 'center';
    if (this.dates.length === this.values.length) {
      ctx.fillText(this.dates[0], xAt(0), h - 6);
      ctx.fillText(this.dates[this.dates.length - 1], xAt(this.values.length - 1), h - 6);
    }
  }

  build() {
    Column({ space: 8 }) {
      Text(this.title)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
      Canvas(this.ctx)
        .width('100%')
        .height(180)
        .onReady(() => {
          this.draw();
        })
    }
    .width('100%')
    .padding(14)
    .borderRadius(18)
    .backgroundColor($r('app.color.glass_fill_weak'))
  }
}
