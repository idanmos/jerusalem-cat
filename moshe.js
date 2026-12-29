// Yemin Moshe: Mishkenot Sha'ananim, the first houses outside the walls (1860), and the Lions Fountain in Bloomfield Garden.
// The outline of the long house and the place of the fountain are from the map. From written sources: a roof crenellated like the
// ramparts, 28 small homes in a row with a door each, iron work brought from Ramsgate; lions of gilded bronze, by Gernot Rumpf.
import * as T from './three.js';
import * as K from './kit.js';
import {kit, STONE, PALE, DARK, GOLD} from './landmark.js';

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

  { // the fountain: a round pool, and lions of gold around a pillar
    const [x, z] = lions, {drum, box} = site(x, z);
    drum(0, -1, 0, 6.6, 6.6, 1.5, PALE, 'ashlar', 36); drum(0, .5, 0, 6.1, 6.1, .06, WATER, 'paint', 36); drum(0, 0, 0, 1.5, 1.2, 2.1, STONE, 'ashlar', 14); drum(0, 2.1, 0, 2, 1.8, .3, PALE, 'plaster', 18);
    const lion = (dx, up, dz, yaw, s) => { // facing +z, sitting
      const here = new T.Matrix4().makeRotationY(yaw).scale(new T.Vector3(s, s, s)).setPosition(x + dx, ground(x, z) + up, z + dz);
      const part = (geo, px, py, pz, sx = 1, sy = 1, sz = 1, tip = 0) => B.geo(geo, new T.Matrix4().makeRotationX(tip).scale(new T.Vector3(sx, sy, sz)).setPosition(px, py, pz).premultiply(here), GOLD, 'gold');
      const ball = (r) => new T.SphereGeometry(r, 14, 10);
      part(ball(.4), 0, .62, -.05, .85, 1.35, .95, .35); part(ball(.4), 0, .35, -.35, 1.15, .85, 1);       // body and haunches
      for (const [r, d] of [[.36, .17], [.27, .27]]) part(new T.TorusGeometry(r, .2, 8, 16), 0, 1.24, d, 1, 1.1, .9); part(ball(.27), 0, 1.28, .42); part(ball(.14), 0, 1.2, .66, 1.2, .8, 1); // mane, head, muzzle
      for (const k of [-1, 1]) { part(new T.CylinderGeometry(.09, .1, .8, 8), k * .2, .4, .34); part(ball(.12), k * .2, .07, .44, 1, .6, 1.4); part(ball(.09), k * .25, 1.58, .42); }
      part(new T.TorusGeometry(.3, .045, 6, 12, PI), .3, .2, -.75); part(ball(.09), .6, .2, -.75);
    };
    for (let i = 0; i < 6; i++) { const a = i * PI / 3; lion(sin(a) * 4.3, .55, cos(a) * 4.3, a, 1.25); box(sin(a) * 4.3, -.2, cos(a) * 4.3, 1.5, .78, 1.5, PALE, 'plaster'); }
    lion(0, 2.4, 0, PI / 2, 1.5);
  }
}
