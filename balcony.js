// Balconies on the real houses that look at the way: where neighbours stand and watch the cat go by.
import * as T from './three.js';
import {inside, polyIn} from './city.js';

const {hypot, atan2, sin, cos, floor, min, max} = Math;
const DEPTH = 1.35, FLOOR = 3.1;

// the best wall of a house for a balcony: long enough, clear, and facing the way
function wallToWay({p, lo, y: top, cx, cz, r}, way, houses) {
  let best = null;
  // most houses are too far from the way for a balcony at all
  const close = [];
  way.forEach((q, at) => { if ((q[0] - cx) ** 2 + (q[1] - cz) ** 2 < (r + 15) ** 2) close.push([q, at]); });
  if (!close.length) return null;
  p.forEach((a, i) => {
    const b = p[(i + 1) % p.length], l = hypot(b[0] - a[0], b[1] - a[1]);
    if (l < 3.2) return;
    const m = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let n = [(b[1] - a[1]) / l, (a[0] - b[0]) / l];
    if (inside(p, m[0] + n[0] * .3, m[1] + n[1] * .3)) n = n.map((v) => -v);
    close.forEach(([q, at]) => {
      const d = hypot(q[0] - m[0], q[1] - m[1]), front = ((q[0] - m[0]) * n[0] + (q[1] - m[1]) * n[1]) / d;
      if (d < 4.5 || d > 15 || front < .45 || best && d - front * 3 > best.score) return;
      // the highest storey that is not much above the cat, with a whole door under the roof
      const storey = floor((min(top - 2.5, q[2] + 1.2) - lo) / FLOOR), y = lo + storey * FLOOR;
      if (storey < 1 || y < q[2] - 5) return;
      best = {score: d - front * 3, at, y, x: m[0], z: m[1], n, w: min(3.4, l - .6)};
    });
  });
  if (!best) return null;
  const x = best.x + best.n[0] * DEPTH, z = best.z + best.n[1] * DEPTH;
  const blocked = houses.some((h) => h.p !== p && h.y > best.y - .5 && hypot(h.cx - x, h.cz - z) < h.r + 1 && (inside(h.p, x, z) || polyIn(h.p, x, z) < .5));
  return blocked || way.some((q) => hypot(q[0] - x, q[1] - z) < 2.4) ? null : best;
}

function build(bins, {x, y, z, yaw, w}, style) {
  const here = new T.Matrix4().makeRotationY(yaw).setPosition(x, y, z);
  const put = (a, b, c, px, py, pz, color, kind) => bins.geo(new T.BoxGeometry(a, b, c), new T.Matrix4().makeTranslation(px, py, pz).premultiply(here), color, kind);
  put(w, .18, DEPTH, 0, -.09, -DEPTH / 2, 0xeadfc8, 'plaster');
  put(1.5, 2.2, .06, 0, 1.1, -.03, 0xefe9dc, 'plaster');
  for (const s of [-1, 1]) put(.62, 2, .05, s * .34, 1.05, -.06, 0x2b3a40, 'paint');
  if (style < .35) {                                       // a parapet of stone
    put(w, .95, .12, 0, .47, .06 - DEPTH, 0xe9d9b8, 'plaster');
    for (const s of [-1, 1]) put(.12, .95, DEPTH, s * (w / 2 - .06), .47, -DEPTH / 2, 0xe9d9b8, 'plaster');
    return;
  }
  const iron = style < .7 ? 0x2c3336 : 0xd9dcd8, bars = floor(w / .16);
  put(w, .05, .06, 0, 1, .04 - DEPTH, iron, 'paint');
  for (let i = 0; i <= bars; i++) put(.022, 1, .022, (i / bars - .5) * (w - .04), .5, .04 - DEPTH, iron, 'paint');
  for (const s of [-1, 1]) {
    put(.05, .05, DEPTH, s * (w / 2 - .03), 1, -DEPTH / 2, iron, 'paint');
    for (let i = 1; i < 8; i++) put(.022, 1, .022, s * (w / 2 - .03), .5, -DEPTH * i / 8, iron, 'paint');
  }
}

// the local -z of a balcony looks out to the way
export function balconies(houses, way, bins, r, count = 26) {
  const found = houses.map((h) => wallToWay(h, way, houses)).filter(Boolean).sort((a, b) => a.at - b.at);
  const step = max(1, found.length / count), out = [];
  for (let k = 0; k < found.length; k += step) {
    const {x, y, z, n, w} = found[floor(k)], place = {x, y, z, w, depth: DEPTH, yaw: atan2(-n[0], -n[1])};
    place.c = cos(place.yaw);
    place.s = sin(place.yaw);
    build(bins(x, z), place, r());
    out.push(place);
  }
  return out;
}
