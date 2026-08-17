/**
 * 汇率通 App 图标生成器（纯 Node，零依赖）
 *
 * 生成三套候选方案，输出到 docs/icon-candidates/：
 *   A 玻璃汇率盘（⇄ 兑换双箭头）
 *   B 双币叠加（¥ 玻璃币 + 紫币）
 *   C 大¥玻璃盘
 *
 * 每个方案输出 512 预览图 + 商店规格 216×216 与 1024×1024。
 *
 * 用法：
 *   node scripts/gen-icon.js                  # 生成全部候选
 *   node scripts/gen-icon.js --apply arrows   # 将指定方案写入 App 图标目录
 */
'use strict';

const zlib = require('zlib');
const fs = require('fs');
const path = require('path');

/* ---------------- PNG 编码 ---------------- */
const CRC_TABLE = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length);
  const typeBuf = Buffer.from(type, 'ascii');
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])));
  return Buffer.concat([len, typeBuf, data, crc]);
}

function encodePng(rgbaInput, w, h) {
  const rgba = Buffer.from(rgbaInput.buffer, rgbaInput.byteOffset, rgbaInput.byteLength);
  const sig = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0);
  ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8;
  ihdr[9] = 6; // RGBA
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (w * 4 + 1)] = 0;
    rgba.copy(raw, y * (w * 4 + 1) + 1, y * w * 4, (y + 1) * w * 4);
  }
  return Buffer.concat([
    sig,
    chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

/* ---------------- 画布 ---------------- */
class Canvas {
  constructor(w, h) {
    this.w = w;
    this.h = h;
    this.data = new Uint8Array(w * h * 4);
  }
  blend(x, y, r, g, b, a) {
    if (x < 0 || y < 0 || x >= this.w || y >= this.h || a <= 0) return;
    const i = (y * this.w + x) * 4;
    const na = a / 255;
    const oa = this.data[i + 3] / 255;
    const outA = na + oa * (1 - na);
    if (outA <= 0) return;
    this.data[i] = Math.round((r * na + this.data[i] * oa * (1 - na)) / outA);
    this.data[i + 1] = Math.round((g * na + this.data[i + 1] * oa * (1 - na)) / outA);
    this.data[i + 2] = Math.round((b * na + this.data[i + 2] * oa * (1 - na)) / outA);
    this.data[i + 3] = Math.round(outA * 255);
  }
  /** 圆头粗线 */
  strokeLine(x1, y1, x2, y2, half, r, g, b, a) {
    const minX = Math.floor(Math.min(x1, x2) - half), maxX = Math.ceil(Math.max(x1, x2) + half);
    const minY = Math.floor(Math.min(y1, y2) - half), maxY = Math.ceil(Math.max(y1, y2) + half);
    const dx = x2 - x1, dy = y2 - y1;
    const len2 = dx * dx + dy * dy;
    for (let y = minY; y <= maxY; y++) {
      for (let x = minX; x <= maxX; x++) {
        let t = len2 === 0 ? 0 : ((x - x1) * dx + (y - y1) * dy) / len2;
        t = Math.max(0, Math.min(1, t));
        const px = x1 + t * dx, py = y1 + t * dy;
        const d = Math.hypot(x - px, y - py);
        if (d < half) {
          const edge = d > half - 1.6 ? (half - d) / 1.6 : 1;
          this.blend(x, y, r, g, b, a * edge);
        }
      }
    }
  }
  /** 实心凸多边形（按边法向量判断） */
  fillPoly(points, r, g, b, a) {
    const minX = Math.floor(Math.min(...points.map(p => p[0])));
    const maxX = Math.ceil(Math.max(...points.map(p => p[0])));
    const minY = Math.floor(Math.min(...points.map(p => p[1])));
    const maxY = Math.ceil(Math.max(...points.map(p => p[1])));
    for (let y = minY; y <= maxY; y++) {
      for (let x = minX; x <= maxX; x++) {
        let inside = true;
        for (let i = 0; i < points.length; i++) {
          const ax = points[i][0], ay = points[i][1];
          const bx = points[(i + 1) % points.length][0], by = points[(i + 1) % points.length][1];
          const cross = (bx - ax) * (y - ay) - (by - ay) * (x - ax);
          if (cross > 0) { inside = false; break; }
        }
        if (inside) this.blend(x, y, r, g, b, a);
      }
    }
  }
  /** 实心圆（带抗锯齿边缘） */
  fillCircle(cx, cy, rad, r, g, b, a) {
    const minX = Math.floor(cx - rad), maxX = Math.ceil(cx + rad);
    const minY = Math.floor(cy - rad), maxY = Math.ceil(cy + rad);
    for (let y = minY; y <= maxY; y++) {
      for (let x = minX; x <= maxX; x++) {
        const d = Math.hypot(x - cx, y - cy);
        if (d < rad) {
          const edge = d > rad - 1.6 ? (rad - d) / 1.6 : 1;
          this.blend(x, y, r, g, b, a * edge);
        }
      }
    }
  }
  /** 圆环（描边） */
  strokeCircle(cx, cy, rad, width, r, g, b, a) {
    const minX = Math.floor(cx - rad - width), maxX = Math.ceil(cx + rad + width);
    const minY = Math.floor(cy - rad - width), maxY = Math.ceil(cy + rad + width);
    for (let y = minY; y <= maxY; y++) {
      for (let x = minX; x <= maxX; x++) {
        const d = Math.abs(Math.hypot(x - cx, y - cy) - rad);
        if (d < width) {
          const edge = d > width - 1.6 ? (width - d) / 1.6 : 1;
          this.blend(x, y, r, g, b, a * edge);
        }
      }
    }
  }
  /** 柔光斑 */
  softGlow(cx, cy, rad, r, g, b, maxA) {
    const minX = Math.max(0, Math.floor(cx - rad)), maxX = Math.min(this.w - 1, Math.ceil(cx + rad));
    const minY = Math.max(0, Math.floor(cy - rad)), maxY = Math.min(this.h - 1, Math.ceil(cy + rad));
    for (let y = minY; y <= maxY; y++) {
      for (let x = minX; x <= maxX; x++) {
        const d = Math.hypot(x - cx, y - cy);
        if (d < rad) {
          const t = 1 - d / rad;
          this.blend(x, y, r, g, b, maxA * t * t);
        }
      }
    }
  }
}

/* ---------------- 公共背景（液态玻璃渐变） ---------------- */
function drawBackground(cv) {
  const c1 = [43, 75, 216], c2 = [101, 84, 246], c3 = [64, 195, 255];
  for (let y = 0; y < cv.h; y++) {
    for (let x = 0; x < cv.w; x++) {
      const t = (x / cv.w + y / cv.h) / 2;
      let r, g, b;
      if (t < 0.5) {
        const k = t / 0.5;
        r = c1[0] + (c2[0] - c1[0]) * k; g = c1[1] + (c2[1] - c1[1]) * k; b = c1[2] + (c2[2] - c1[2]) * k;
      } else {
        const k = (t - 0.5) / 0.5;
        r = c2[0] + (c3[0] - c2[0]) * k; g = c2[1] + (c3[1] - c2[1]) * k; b = c2[2] + (c3[2] - c2[2]) * k;
      }
      cv.blend(x, y, r, g, b, 255);
    }
  }
  for (let y = 0; y < cv.h; y++) {
    for (let x = 0; x < cv.w; x++) {
      const t = Math.max(0, Math.min(1, (y - 320) / 260));
      cv.blend(x, y, 20, 10, 90, 42 * t);
    }
  }
}

/** 玻璃圆盘（半透明填充 + 高光描边 + 顶部镜面反光） */
function drawGlassDisc(cv, cx, cy, rad, fillA, rimA) {
  cv.fillCircle(cx, cy, rad, 255, 255, 255, fillA);
  cv.strokeCircle(cx, cy, rad, 4, 255, 255, 255, rimA);
  cv.softGlow(cx - rad * 0.35, cy - rad * 0.55, rad * 1.05, 255, 255, 255, 90);
}

/** ¥ 符号 */
function drawYen(cv, cx, cy, scale, half, alpha) {
  const W = 255, A = alpha;
  cv.strokeLine(cx, cy - 100 * scale, cx, cy + 102 * scale, half, W, W, W, A);
  cv.strokeLine(cx - 60 * scale, cy - 82 * scale, cx, cy - 16 * scale, half, W, W, W, A);
  cv.strokeLine(cx + 60 * scale, cy - 82 * scale, cx, cy - 16 * scale, half, W, W, W, A);
  cv.strokeLine(cx - 50 * scale, cy + 56 * scale, cx + 50 * scale, cy + 56 * scale, half * 0.95, W, W, W, A);
  cv.strokeLine(cx - 42 * scale, cy + 92 * scale, cx + 42 * scale, cy + 92 * scale, half * 0.95, W, W, W, A);
}

/** ⇄ 兑换双箭头（三角形 + 连接竖杆） */
function drawExchangeArrows(cv, cx, cy, s, alpha) {
  const W = 255, A = alpha;
  cv.fillPoly([
    [cx + 34 * s, cy - 66 * s],
    [cx - 40 * s, cy - 18 * s],
    [cx + 34 * s, cy + 30 * s],
  ], W, W, W, A);
  cv.fillPoly([
    [cx - 34 * s, cy + 18 * s],
    [cx + 40 * s, cy + 66 * s],
    [cx - 34 * s, cy + 82 * s],
  ], W, W, W, A);
  cv.strokeLine(cx - 30 * s, cy - 8 * s, cx - 30 * s, cy + 56 * s, 13 * s, W, W, W, A);
}

/* ---------------- 三个方案 ---------------- */
function variantArrows(cv) {
  drawBackground(cv);
  cv.softGlow(120, 110, 260, 140, 190, 255, 60);
  cv.softGlow(430, 430, 220, 255, 255, 255, 40);
  drawGlassDisc(cv, 256, 256, 152, 40, 230);
  drawExchangeArrows(cv, 256, 246, 1.15, 255);
  cv.softGlow(160, 120, 160, 255, 255, 255, 70);
}

function variantCoins(cv) {
  drawBackground(cv);
  cv.softGlow(110, 400, 240, 140, 190, 255, 55);
  cv.fillCircle(304, 208, 118, 123, 92, 255, 235);
  cv.strokeCircle(304, 208, 118, 5, 255, 255, 255, 200);
  cv.softGlow(270, 165, 70, 255, 255, 255, 70);
  cv.fillCircle(212, 302, 128, 255, 255, 255, 55);
  cv.strokeCircle(212, 302, 128, 4, 255, 255, 255, 235);
  cv.softGlow(160, 235, 110, 255, 255, 255, 80);
  cv.softGlow(240, 400, 130, 64, 195, 255, 40);
  drawYen(cv, 212, 302, 0.98, 19, 255);
}

function variantYen(cv) {
  drawBackground(cv);
  cv.softGlow(120, 110, 260, 140, 190, 255, 60);
  cv.softGlow(430, 430, 220, 255, 255, 255, 40);
  drawGlassDisc(cv, 256, 256, 150, 42, 225);
  drawYen(cv, 256, 256, 1.02, 21, 255);
  cv.softGlow(160, 120, 160, 255, 255, 255, 70);
}

/* ---------------- 缩放（双线性） ---------------- */
function resize(buf, w, h, nw, nh) {
  const out = new Uint8Array(nw * nh * 4);
  const sx = w / nw, sy = h / nh;
  for (let y = 0; y < nh; y++) {
    for (let x = 0; x < nw; x++) {
      const fx = (x + 0.5) * sx - 0.5, fy = (y + 0.5) * sy - 0.5;
      const x0 = Math.floor(fx), y0 = Math.floor(fy);
      const tx = fx - x0, ty = fy - y0;
      const cx0 = Math.max(0, Math.min(w - 1, x0)), cx1 = Math.max(0, Math.min(w - 1, x0 + 1));
      const cy0 = Math.max(0, Math.min(h - 1, y0)), cy1 = Math.max(0, Math.min(h - 1, y0 + 1));
      const o = (y * nw + x) * 4;
      for (let c = 0; c < 4; c++) {
        const v = buf[(cy0 * w + cx0) * 4 + c] * (1 - tx) * (1 - ty) +
          buf[(cy0 * w + cx1) * 4 + c] * tx * (1 - ty) +
          buf[(cy1 * w + cx0) * 4 + c] * (1 - tx) * ty +
          buf[(cy1 * w + cx1) * 4 + c] * tx * ty;
        out[o + c] = Math.round(v);
      }
    }
  }
  return out;
}

/* ---------------- 主流程 ---------------- */
const SIZE = 512;
const VARIANTS = {
  arrows: { name: 'A-玻璃汇率盘', fn: variantArrows },
  coins: { name: 'B-双币叠加', fn: variantCoins },
  yen: { name: 'C-大¥玻璃盘', fn: variantYen },
};

const args = process.argv.slice(2);
const applyIdx = args.indexOf('--apply');
const applyVariant = applyIdx >= 0 ? args[applyIdx + 1] : null;

const outDir = path.join(__dirname, '..', 'docs', 'icon-candidates');
fs.mkdirSync(outDir, { recursive: true });

function render(variant) {
  const cv = new Canvas(SIZE, SIZE);
  VARIANTS[variant].fn(cv);
  return Buffer.from(cv.data);
}

if (applyVariant) {
  if (!VARIANTS[applyVariant]) {
    console.error('未知方案:', applyVariant, '可用:', Object.keys(VARIANTS).join(', '));
    process.exit(1);
  }
  const master = render(applyVariant);
  const targets = [
    path.join(__dirname, '..', 'AppScope', 'resources', 'base', 'media', 'app_icon.png'),
    path.join(__dirname, '..', 'entry', 'src', 'main', 'resources', 'base', 'media', 'app_icon.png'),
  ];
  for (const t of targets) {
    fs.writeFileSync(t, encodePng(master, SIZE, SIZE));
    console.log('已应用图标:', t);
  }
} else {
  for (const key of Object.keys(VARIANTS)) {
    const meta = VARIANTS[key];
    const master = render(key);
    const buf512 = encodePng(master, SIZE, SIZE);
    const buf216 = encodePng(resize(master, SIZE, SIZE, 216, 216), 216, 216);
    const buf1024 = encodePng(resize(master, SIZE, SIZE, 1024, 1024), 1024, 1024);
    fs.writeFileSync(path.join(outDir, `${meta.name}-512.png`), buf512);
    fs.writeFileSync(path.join(outDir, `${meta.name}-216.png`), buf216);
    fs.writeFileSync(path.join(outDir, `${meta.name}-1024.png`), buf1024);
    console.log(`生成 ${meta.name}: 512 / 216 / 1024`);
  }
  console.log('输出目录:', outDir);
}
