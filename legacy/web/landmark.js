// What a building made by hand is put together from: shapes placed from its own middle, walls on a true outline, windows.
import * as T from './three.js';

const {PI, sin, cos} = Math;
export const STONE = 0xe6d6b2, PALE = 0xf3e8cf, WHITE = 0xf6f1e4, DARK = 0x2b2822, SLATE = 0x4a4f55, TILE = 0xb4593c, GOLD = 0xffc24a;

export function kit(B, ground) {
  // everything of one building is placed from its own middle, turned with it
  const site = (x, z, turn = 0, lift = 0) => {
    const here = new T.Matrix4().makeRotationY(turn).setPosition(x, ground(x, z) + lift, z);
    const put = (geo, px, up, pz, color, kind = 'ashlar', yaw = 0) => B.geo(geo, new T.Matrix4().makeRotationY(yaw).setPosition(px, up, pz).premultiply(here), color, kind);
    const box = (px, up, pz, w, h, d, color, kind) => put(new T.BoxGeometry(w, h, d), px, up + h / 2, pz, color, kind);
    const drum = (px, up, pz, r0, r1, h, color, kind, sides = 20) => put(new T.CylinderGeometry(r1, r0, h, sides), px, up + h / 2, pz, color, kind);
    const lathe = (px, up, pz, line, color, kind, sides = 24) => put(new T.LatheGeometry(line.map(([r, y]) => new T.Vector2(r, y)), sides), px, up, pz, color, kind);
    // a window with a round head, looking out along `yaw`, `out` metres from (px, pz)
    const arch = (px, up, pz, yaw, out, w, h) => {
      const x1 = px + sin(yaw) * out, z1 = pz + cos(yaw) * out;
      put(new T.PlaneGeometry(w, h), x1, up + h / 2, z1, DARK, 'plain', yaw);
      put(new T.CircleGeometry(w / 2, 14, 0, PI), x1, up + h, z1, DARK, 'plain', yaw);
    };
    const cross = (px, up, pz, s, color = GOLD, kind = 'gold') => { box(px, up, pz, .1 * s, 1.7 * s, .1 * s, color, kind); box(px, up + 1.05 * s, pz, .95 * s, .1 * s, .1 * s, color, kind); };
    return {put, box, drum, lathe, arch, cross};
  };
  // one layer of a building on an outline, `out` metres wider than it
  const layer = (line, from, to, color, kind = 'ashlar', out = 0) => {
    const [mx, mz] = [0, 1].map((k) => line.reduce((s, q) => s + q[k], 0) / line.length);
    const shape = new T.Shape(line.map(([x, z]) => { const d = Math.hypot(x - mx, z - mz); return new T.Vector2(x + (x - mx) / d * out, -z - (z - mz) / d * out); }));
    B.geo(new T.ExtrudeGeometry(shape, {depth: to - from, bevelEnabled: false}).rotateX(-PI / 2), new T.Matrix4().makeTranslation(0, from, 0), color, kind);
  };
  // plain stone walls on a true outline, with a flat roof and a low rim: from under the ground up to `top`
  const mass = (line, top, color) => {
    layer(line, Math.min(...line.map(([x, z]) => ground(x, z))) - 1, top, color);
    layer(line, top - .1, top + .35, PALE, 'plaster', .35);
  };
  // windows with round heads all along the walls of an outline
  const windows = (line, up, w, h, step) => line.forEach(([x0, z0], i) => {
    const [x1, z1] = line[(i + 1) % line.length], long = Math.hypot(x1 - x0, z1 - z0), n = Math.floor(long / step), yaw = Math.atan2(z1 - z0, x0 - x1);
    for (let k = 0; k < n; k++) { const t = (k + .5) / n, m = new T.Matrix4().makeRotationY(yaw).setPosition(x0 + (x1 - x0) * t + sin(yaw) * .05, up, z0 + (z1 - z0) * t + cos(yaw) * .05); B.geo(new T.PlaneGeometry(w, h), m, DARK, 'plain'); B.geo(new T.CircleGeometry(w / 2, 14, 0, PI), m.clone().multiply(new T.Matrix4().makeTranslation(0, h / 2, 0)), DARK, 'plain'); }
  });
  const each = (f) => { for (let i = 0; i < 4; i++) f(i * PI / 2); };
  return {site, layer, mass, windows, each};
}
