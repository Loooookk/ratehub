import { display, window } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { Hinge } from '../model/FoldPlan';

export class FoldService {
  private main: window.Window | undefined;
  private supported: boolean = false;
  private readonly changed = (): void => {
    this.sync();
  };

  attach(win: window.Window): void {
    this.main = win;
    try {
      this.supported = display.isFoldable();
      if (!this.supported) {
        return;
      }
      display.on('foldStatusChange', this.changed);
      display.on('foldDisplayModeChange', this.changed);
      win.on('windowRectChange', this.changed);
      this.sync();
    } catch {
      this.sync();
    }
  }

  detach(): void {
    if (this.supported) {
      try {
        display.off('foldStatusChange', this.changed);
      } catch {}
      try {
        display.off('foldDisplayModeChange', this.changed);
      } catch {}
      try {
        this.main?.off('windowRectChange', this.changed);
      } catch {}
    }
    this.main = undefined;
    this.supported = false;
    AppStorage.setOrCreate<string>('app_fold_bounds', '[]');
  }

  sync(): void {
    let bars: Hinge[] = [];
    try {
      if (this.main && this.supported) {
        const status = Number(display.getFoldStatus());
        // API 15+ double-hinge devices also report partially open modes.
        if (status === 3 || status === 13 || status === 21 || status === 22 || status === 23) {
          bars = this.measure(this.main);
        }
      }
    } catch {
      // On conventional displays or during a display switch use the current window size.
    }
    AppStorage.setOrCreate<string>('app_fold_bounds', JSON.stringify(bars));
  }

  private measure(win: window.Window): Hinge[] {
    try {
      const screen = display.getDefaultDisplaySync();
      let region = display.getCurrentFoldCreaseRegion();
      let live = false;
      if (canIUse('SystemCapability.Window.SessionManager') && deviceInfo.sdkApiVersion >= 20) {
        try {
          const current = screen.getLiveCreaseRegion();
          if (current && current.displayId === screen.id && current.creaseRects.length > 0) {
            region = current;
            live = true;
          }
        } catch {}
      }
      if (!region || region.displayId !== screen.id) {
        return [];
      }
      const bounds = win.getWindowProperties().windowRect;
      const sys = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const nav = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const x = bounds.left + sys.leftRect.width;
      const y = bounds.top + sys.topRect.height;
      const w = bounds.width - sys.leftRect.width - sys.rightRect.width;
      const h = bounds.height - sys.topRect.height - Math.max(sys.bottomRect.height, nav.bottomRect.height);
      if (w <= 0 || h <= 0) {
        return [];
      }
      const output: Hinge[] = [];
      region.creaseRects.forEach((r: display.Rect) => {
        const bar = new Hinge();
        let left = r.left;
        let top = r.top;
        let width = r.width;
        let height = r.height;
        // Static crease coordinates can be based on the landscape panel. Choose the
        // axis that corresponds to the full length of the reported crease.
        const portraitWidth = screen.rotation % 2 === 0 ? screen.width : screen.height;
        const portraitHeight = screen.rotation % 2 === 0 ? screen.height : screen.width;
        const horizontal = r.width > r.height;
        const length = horizontal ? r.width : r.height;
        const normal = horizontal ? portraitWidth : portraitHeight;
        const swapped = horizontal ? portraitHeight : portraitWidth;
        const offset = Math.abs(length - swapped) < Math.abs(length - normal) ? 1 : 0;
        const rotation = (screen.rotation + 4 - offset) % 4;
        if (!live && (rotation === 1 || rotation === 3)) {
          left = rotation === 1 ? screen.width - r.top - r.height : r.top;
          top = rotation === 1 ? r.left : screen.height - r.left - r.width;
          width = r.height;
          height = r.width;
        } else if (!live && rotation === 2) {
          left = screen.width - r.left - r.width;
          top = screen.height - r.top - r.height;
        }
        bar.x = (left - x) / w;
        bar.y = (top - y) / h;
        bar.width = width / w;
        bar.height = height / h;
        output.push(bar);
      });
      return output;
    } catch {
      return [];
    }
  }
}
