// Paints the cartoon skybox faces: a seamless gradient by elevation, with round puffy clouds.
// Run: node tools/looktest/sky.js
const fs = require("fs"), zlib = require("zlib"), path = require("path");
const OUT = path.join(__dirname, "../../assets/blender/export/m7/looktest");
const N = 1024;
const stops = [[-1.6, [176, 222, 250]], [-0.02, [206, 238, 255]], [0.12, [170, 222, 255]], [0.5, [92, 178, 248]], [1.6, [48, 132, 232]]];
function sky(el) {
  for (let i = 1; i < stops.length; i++) {
    if (el <= stops[i][0]) {
      let t = (el - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]);
      t = t * t * (3 - 2 * t);
      return stops[i - 1][1].map((a, k) => a + (stops[i][1][k] - a) * t);
    }
  }
  return stops[stops.length - 1][1];
}
// Cloud = circles [dx, dy, r] on a flat base; positions in face units (-1..1, up positive).
const PUFF = [[-0.17, 0.03, 0.06], [-0.09, 0.07, 0.09], [0.02, 0.1, 0.115], [0.12, 0.06, 0.085], [0.19, 0.025, 0.05]];
const CLOUDS = { sideA: [[-0.45, 0.3, 1.0], [0.38, 0.17, 0.75], [0.12, 0.55, 0.6]], sideB: [[0.42, 0.36, 1.05], [-0.3, 0.2, 0.8], [-0.62, 0.52, 0.5]] };
function cloud(list, u, v) {
  let best = 0, shade = 1;
  for (const [cx, cy, s] of list) {
    const x = (u - cx) / s, y = (v - cy) / s;
    let d = 1;
    for (const [px, py, r] of PUFF) d = Math.min(d, Math.hypot(x - px, y - py) - r);
    d = Math.max(d, -y); // flat base
    const a = Math.min(1, Math.max(0, 0.5 - d * s * N * 0.12));
    if (a > best) { best = a; shade = Math.min(1, 0.35 + y / 0.16); }
  }
  return [best, shade];
}
function crc(buf) { let c, r = ~0; for (const b of buf) { c = (r ^ b) & 255; for (let k = 0; k < 8; k++) c = c & 1 ? (c >>> 1) ^ 0xedb88320 : c >>> 1; r = (r >>> 8) ^ c; } return ~r >>> 0; }
function png(file, n, pixel) {
  const raw = Buffer.alloc(n * (n * 3 + 1));
  for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
    const c = pixel(((i + 0.5) / n) * 2 - 1, 1 - ((j + 0.5) / n) * 2);
    const dither = Math.random() - 0.5; // hides banding in the gradient
    for (let k = 0; k < 3; k++) raw[j * (n * 3 + 1) + 1 + i * 3 + k] = Math.max(0, Math.min(255, Math.round(c[k] + dither)));
  }
  const chunk = (type, data) => { const b = Buffer.concat([Buffer.from(type), data]), l = Buffer.alloc(4), e = Buffer.alloc(4); l.writeUInt32BE(data.length); e.writeUInt32BE(crc(b)); return Buffer.concat([l, b, e]); };
  const head = Buffer.alloc(13); head.writeUInt32BE(n, 0); head.writeUInt32BE(n, 4); head[8] = 8; head[9] = 2;
  fs.writeFileSync(path.join(OUT, file), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", head), chunk("IDAT", zlib.deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]));
}
for (const name of ["sideA", "sideB"]) png(`sky_${name}.png`, N, (u, v) => {
  const base = sky(Math.atan(v / Math.hypot(1, u)));
  const [a, s] = cloud(CLOUDS[name], u, v);
  const c = [214 + 41 * s, 230 + 25 * s, 250 + 5 * s];
  return base.map((b, k) => b + (c[k] - b) * a);
});
png("sky_up.png", 512, (u, v) => sky(Math.atan2(1, Math.hypot(u, v))));
png("sky_down.png", 64, () => sky(-1));
