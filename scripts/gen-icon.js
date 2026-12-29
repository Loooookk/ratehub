// Generate the two HarmonyOS 1024px layers and store/launch artwork from the same primitives.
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

const root=path.join(__dirname,'..');
const media=path.join(root,'AppScope/resources/base/media');
const size=1024;
const bg=new Canvas(size,size), fg=new Canvas(size,size), full=new Canvas(size,size);
for(let y=0;y<size;y++) {
  const t=y/(size-1);
  for(let x=0;x<size;x++) {
    bg.blend(x,y,74-28*t,132-60*t,248-38*t,255);
  }
}
bg.softGlow(96,92,850,86,232,255,135);
bg.softGlow(880,680,830,111,70,241,206);
fg.fillCircle(512,512,320,255,255,255,36);
fg.strokeCircle(512,512,320,6,255,255,255,187);
fg.softGlow(399,367,245,255,255,255,65);
for (const d of [-1,1]) {
  const y=512-d*76;
  fg.strokeLine(512-d*154,y,512+d*154,y,29,255,255,255,255);
  fg.strokeLine(512+d*154,y,512+d*65,y-d*92,29,255,255,255,255);
}
for(let i=0;i<bg.data.length;i+=4) {
  const alpha=fg.data[i+3]/255;
  for(let k=0;k<3;k++) full.data[i+k]=Math.round(fg.data[i+k]*alpha+bg.data[i+k]*(1-alpha));
  full.data[i+3]=255;
}
fs.writeFileSync(path.join(media,'rh_foreground.png'),encodePng(fg.data,size,size));
fs.writeFileSync(path.join(media,'rh_background.png'),encodePng(bg.data,size,size));
fs.writeFileSync(path.join(media,'app_icon.png'),encodePng(resize(full.data,size,size,512,512),512,512));
fs.writeFileSync(path.join(root,'docs/publish/icon-216.png'),encodePng(resize(full.data,size,size,216,216),216,216));
fs.writeFileSync(path.join(root,'docs/publish/icon-1024.png'),encodePng(full.data,size,size));
