// Coordinates in this file are relative to the app's usable window, not the full display.
export class Hinge {
  x: number = 0;
  y: number = 0;
  width: number = 0;
  height: number = 0;
}

export class Pane {
  x: number = 0;
  y: number = 0;
  width: number = 0;
  height: number = 0;

  constructor(x: number, y: number, width: number, height: number) {
    this.x = x;
    this.y = y;
    this.width = width;
    this.height = height;
  }
}

export class FoldPlan {
  main: Pane;
  side: Pane | null = null;

  constructor(width: number, height: number, hinges: Hinge[]) {
    this.main = new Pane(0, 0, width, height);
    if (width <= 0 || height <= 0 || hinges.length === 0) {
      return;
    }
    const bars = hinges.filter((h: Hinge) => h.x < 1 && h.y < 1 &&
      h.x + h.width > 0 && h.y + h.height > 0 && h.width >= 0 && h.height >= 0);
    if (!bars.length) {
      return;
    }
    const horizontal = bars[0].width >= bars[0].height;
    const extent = horizontal ? height : width;
    const minimum = horizontal ? 178 : 282;
    const segments: Pane[] = [];
    let last = 0;
    bars.sort((a: Hinge, b: Hinge) => horizontal ? a.y - b.y : a.x - b.x);
    for (let i = 0; i <= bars.length; i++) {
      const end = i === bars.length ? extent :
        Math.max(0, (horizontal ? bars[i].y : bars[i].x) * extent - 10);
      if (end > last) {
        segments.push(horizontal ? new Pane(0, last, width, end - last) : new Pane(last, 0, end - last, height));
      }
      if (i < bars.length) {
        const h = bars[i];
        last = Math.max(last, (horizontal ? h.y + h.height : h.x + h.width) * extent + 10);
      }
    }
    const suitable = segments.filter((p: Pane) => (horizontal ? p.height : p.width) >= minimum);
    if (suitable.length) {
      // Keep controls on the lower panel in tabletop mode, or on the right in book mode.
      this.main = suitable[suitable.length - 1];
      if (suitable.length > 1) {
        this.side = suitable[0];
      }
    } else if (segments.length) {
      // On a very small floating window retain the larger readable part.
      const largest = segments.sort((a: Pane, b: Pane) => b.width * b.height - a.width * a.height)[0];
      if (largest.width >= 240 && largest.height >= 130) {
        this.main = largest;
      }
    }
  }
}
