// Yemin Moshe: Mishkenot Sha'ananim, the first houses outside the walls (1860), and the Lions Fountain in Bloomfield Garden.
// The outline of the long house and the place of the fountain are from the map. From written sources: a roof crenellated like the
// ramparts, 28 small homes in a row with a door each, iron work brought from Ramsgate; the fountain by Gernot Rumpf, 1989:
// bronze and gold plate, lions around a tree of life. How many lions, their pose and the size of the pool are estimates.
import * as T from './three.js';
import * as K from './kit.js';
import {kit, STONE, PALE, DARK, GOLD} from './landmark.js';
import {lion} from './lions.js';

const {PI, sin, cos, hypot, atan2, round, min} = Math;
const IRON = 0x3d5a4c, DOOR = 0x4f7a86, WATER = 0x5fa3b5;

// the middle of the long roof, where the cat runs
export function mishkenot(b, p, w, len, y) {
  b.bin().add(K.collect(() => K.box(0, -.3, 0, w, .3, len + .1, 0xe9ddc6, 4)), p.x, y, p.z, p.yaw);
}

export function moshe(B, ground, {row, top, away, lions}) {
  const {site, layer} = kit(B, ground), deep = min(...row.map(([x, z]) => ground(x, z))) - 1;
  layer(row, deep, top - .1, STONE); layer(row, top - .55, top - .3, PALE, 'plaster', .12); layer(row, top - .1, top - .06, 0xe2d5bb, 'plaster', -.4);
  row.forEach(([x0, z0], i) => {
    const [x1, z1] = row[(i + 1) % row.length], long = hypot(x1 - x0, z1 - z0), yaw = atan2(z1 - z0, x0 - x1);
    const on = (geo, t, up, out, color, kind) => B.geo(geo, new T.Matrix4().makeRotationY(yaw).setPosition(x0 + (x1 - x0) * t + sin(yaw) * out, up, z0 + (z1 - z0) * t + cos(yaw) * out), color, kind);
    const inWay = (t) => away.some(([ax, az, bx, bz]) => { const x = x0 + (x1 - x0) * t, z = z0 + (z1 - z0) * t; return x > ax && x < bx && z > az && z < bz; });
    const teeth = round(long / 1.7);
    for (let k = 0; k < teeth; k++) { const t = (k + .5) / teeth; if (!inWay(t)) on(new T.BoxGeometry(.95, .95, .45), t, top + .35, -.23, STONE, 'ashlar'); }
    // homes side by side: a door and a window with round heads
    const homes = round(long / 7.8);
    for (let k = 0; k < homes; k++) for (const [side, w, h, color] of [[-1.7, 1.15, 2.1, DOOR], [1.5, 1, 1.3, DARK]]) {
      const t = (k + .5 + side / long * homes) / homes, x = x0 + (x1 - x0) * t, z = z0 + (z1 - z0) * t, up = Math.max(ground(x, z), top - 5.6) + (color === DOOR ? .1 : 1);
      on(new T.PlaneGeometry(w + .4, h + .2), t, up + h / 2, .04, PALE, 'plaster'); on(new T.CircleGeometry(w / 2 + .2, 14, 0, PI), t, up + h, .04, PALE, 'plaster');
      on(new T.PlaneGeometry(w, h), t, up + h / 2, .07, color, 'paint'); on(new T.CircleGeometry(w / 2, 14, 0, PI), t, up + h, .07, DARK, 'plain');
    }
    if (long < 60 || sin(yaw) < 0) return; // the porch of iron, all along the front that looks to the walls
    const posts = round(long / 3.9);
    on(new T.BoxGeometry(long, .12, 2.5), .5, top - 1.7, 1.25, IRON, 'paint'); on(new T.BoxGeometry(long, .3, .08), .5, top - 1.85, 2.5, IRON, 'paint');
    for (let k = 0; k <= posts; k++) on(new T.CylinderGeometry(.06, .08, 6, 8), k / posts, top - 4.8, 2.4, IRON, 'paint');
  });

  { // the fountain: a round pool, a tree of life whose bent trunks part three ways in three stages, Noah's dove on top, and the lions
    const [x, z] = lions, {put, drum, box, lathe} = site(x, z), bronze = [0xb98a3c, 'bronze'];
    drum(0, -1, 0, 6.6, 6.6, 1.5, PALE, 'ashlar', 36); drum(0, .5, 0, 6.1, 6.1, .06, WATER, 'paint', 36);
    drum(0, 0, 0, 1.5, 1.3, 1, PALE, 'ashlar', 18);
    for (let stage = 0; stage < 3; stage++) for (let i = 0; i < 3; i++) {
      const a = (i + stage / 2) * PI * 2 / 3, up = .9 + stage * 1.35, out = 1.7 - stage * .35, on = (r, y) => new T.Vector3(sin(a) * r, up + y, cos(a) * r);
      const bough = new T.CatmullRomCurve3([on(.12, 0), on(.2, .9), on(out * .6, 1.5), on(out, 1.45), on(out + .18, 1.12)]);
      put(new T.TubeGeometry(bough, 16, .17 - stage * .035, 8), 0, 0, 0, ...bronze);
      for (let k = 0; k < 7; k++) { const q = bough.getPoint(.5 + k * .08); put(new T.SphereGeometry(.2, 8, 6).scale(1, .35, .6), q.x + sin(k * 2.4) * .16, q.y + .14, q.z + cos(k * 2.4) * .16, 0xc99a45, 'bronze', k * 1.3); }
      const drop = on(out + .18, 1.12); drum(drop.x, .5 - 0, drop.z, .035, .02, drop.y - .5, 0xdff1f5, 'glass', 6);
    }
    lathe(0, .9, 0, [[.34, 0], [.24, .8], [.2, 2.4], [.12, 3.9], [.02, 4.6]], ...bronze, 10);
    put(new T.SphereGeometry(.2, 12, 8).scale(.8, .8, 1.5), 0, 5.55, 0, GOLD, 'gold'); put(new T.SphereGeometry(.12, 10, 8), 0, 5.75, .27, GOLD, 'gold');
    for (const s of [-1, 1]) put(new T.SphereGeometry(.3, 10, 6).scale(1.2, .12, .6), s * .35, 5.68, -.05, GOLD, 'gold');
    for (let i = 0; i < 4; i++) {
      const a = PI / 4 + i * PI / 2, px = sin(a) * 4.4, pz = cos(a) * 4.4;
      put(new T.BoxGeometry(2, .95, 2.8), px, .3, pz, PALE, 'ashlar', a);
      lion(B, 'sit', x + px, ground(x, z) + .77, z + pz, a, 1.35, 0xd9a441, 'gold');
    }
  }
}
