// The southern walls: the citadel by Jaffa Gate, Zion Gate with its scars of 1948, and the abbey on Mount Zion. Outlines,
// the courtyard of the citadel included, are those of the map. From written sources: walls of twelve metres, a north-east
// tower with huge ancient stones below and smaller ones above, bullet holes and a plaque on the gate, a round abbey with
// four towers and a bell tower with clocks whose head looks like a helmet. Heights of towers and details are estimates.
import * as T from './three.js';
import {kit, STONE, PALE, DARK, SLATE, WHITE} from './landmark.js';

const {PI, sin, cos, atan2, hypot} = Math, WALL = 0xe2d0a8, OLD = 0xd8c49a;

export function ramparts(B, ground, {citadel, court, gate, abbey, tops, keep, corner, away}) {
  const {site, layer} = kit(B, ground);
  const flat = (line) => new T.Shape(line.map(([x, z]) => new T.Vector2(x, -z)));
  // battlements along an outline, not where the cat runs
  const merlons = (line, top) => line.forEach(([x0, z0], i) => {
    const [x1, z1] = line[(i + 1) % line.length], long = hypot(x1 - x0, z1 - z0), n = Math.round(long / 1.9), yaw = atan2(z1 - z0, x0 - x1);
    for (let k = 0; k < n; k++) {
      const t = (k + .5) / n, x = x0 + (x1 - x0) * t - sin(yaw) * .35, z = z0 + (z1 - z0) * t - cos(yaw) * .35;
      if (away.some(([ax, az, bx, bz]) => x > ax && x < bx && z > az && z < bz)) continue;
      B.geo(new T.BoxGeometry(1.05, 1.5, .6), new T.Matrix4().makeRotationY(yaw).setPosition(x, top + .75, z), WALL, 'ashlar');
    }
  });

  { // the citadel: walls around an open courtyard, and its towers
    const shape = flat(citadel); shape.holes.push(new T.Path(court.map(([x, z]) => new T.Vector2(x, -z))));
    B.geo(new T.ExtrudeGeometry(shape, {depth: tops.citadel + 17, bevelEnabled: false}).rotateX(-PI / 2), new T.Matrix4().makeTranslation(0, -17, 0), WALL, 'ashlar');
    merlons(citadel, tops.citadel);
    for (const [line, up] of corner) { layer(line, -17, tops.citadel + up, WALL); if (up > 0) merlons(line, tops.citadel + up); }
    const base = Math.min(...keep.map(([x, z]) => ground(x, z)));
    layer(keep, base - 1, base + 11, OLD, 'block', .35); layer(keep, base + 11, base + 19, WALL); merlons(keep, base + 19);
    const {box} = site(1455, 965); // ruins and an arch in the courtyard
    for (const [x, z, w, h, d] of [[-6, -8, 9, 1.6, .9], [-10, -3, .9, 2.2, 8], [3, 5, 7, 1.2, .9], [6, 9, .9, 1.8, 7], [-3, 14, 8, 1.4, .9]]) box(x, -.5, z, w, h, d, OLD, 'block');
  }

  { // Zion Gate
    const {line, face: [x, z, yaw]} = gate, base = ground(x, z), top = tops.gate;
    layer(line, base - 2, top, WALL); merlons(line, top);
    const on = (geo, px, up, out, color, kind = 'ashlar') => B.geo(geo, new T.Matrix4().makeRotationY(yaw).setPosition(x + cos(yaw) * px + sin(yaw) * out, base + up, z - sin(yaw) * px + cos(yaw) * out), color, kind);
    const pointed = (w, h) => { const s = new T.Shape(), r = w / 2; s.moveTo(-r, 0); s.lineTo(r, 0); s.lineTo(r, h); s.quadraticCurveTo(r * .9, h + r * .8, 0, h + r * 1.25); s.quadraticCurveTo(-r * .9, h + r * .8, -r, h); return s; };
    const frame = pointed(5.6, 5.4); frame.holes.push(new T.Path(pointed(4.5, 5.1).getPoints(10)));
    on(new T.ExtrudeGeometry(frame, {depth: .5, bevelEnabled: false}), 0, 0, 0, PALE, 'plaster');
    on(new T.ShapeGeometry(pointed(4.5, 5.1)), 0, 0, .06, OLD, 'plaster');
    on(new T.ShapeGeometry(pointed(3.3, 3.2)), 0, 0, .1, DARK, 'plain');
    on(new T.BoxGeometry(2, .8, .12), 0, 6.3, .12, WHITE, 'plaster');
    for (const px of [-3.9, 3.9]) { // a small turret on brackets on either side
      on(new T.BoxGeometry(1.5, 2.2, .9), px, 7.6, .4, WALL); on(new T.BoxGeometry(1.7, .25, 1.1), px, 8.8, .4, PALE, 'plaster');
      for (const s of [-.5, .5]) on(new T.BoxGeometry(.3, .7, .6), px + s, 6.2, .25, PALE, 'plaster');
      on(new T.BoxGeometry(.18, .9, .05), px, 7.7, .87, DARK, 'plain');
    }
    let seed = 7; const r = () => (seed = seed * 16807 % 2147483647) / 2147483647;
    for (let i = 0; i < 90; i++) { // bullet holes
      const px = (r() - .5) * 9, up = .8 + r() * 6.6; if (Math.abs(px) < 2.95 && up < 7.3) continue;
      on(new T.CircleGeometry(.04 + r() * r() * .13, 7), px, up, .03, 0x6a5a42, 'plain');
    }
  }

  { // the abbey
    const [x, z] = abbey, {box, drum, arch, lathe} = site(x, z);
    drum(0, -2, 0, 13, 13, 22, STONE, 'ashlar', 28); drum(0, 12, 0, 13.3, 13.3, .5, PALE, 'plaster', 28); drum(0, 19.8, 0, 13.6, 13.6, .7, PALE, 'plaster', 28);
    for (let i = 0; i < 16; i++) { const a = i * PI / 8; arch(0, 14, 0, a, 13.08, 1.6, 3.4); if (i % 2) arch(0, 4, 0, a, 13.08, 1.3, 4); }
    drum(0, 20.4, 0, 13.9, .3, 16.5, SLATE, 'bronze', 28);
    for (let i = 0; i < 4; i++) { // the four towers
      const a = PI / 4 + i * PI / 2, px = cos(a) * 13, pz = sin(a) * 13;
      drum(px, -2, pz, 3, 3, 26, STONE, 'ashlar', 12); drum(px, 23.9, pz, 3.3, 3.3, .5, PALE, 'plaster', 12); drum(px, 24.3, pz, 3.4, .15, 7.4, SLATE, 'bronze', 12);
      for (let k = 0; k < 6; k++) arch(px, 19.4, pz, k * PI / 3, 2.94, .8, 2);
    }
    const tz = 34, W = 8; // the bell tower
    box(8, -2, tz, W, 38, W, STONE); for (const up of [22, 35.6]) box(8, up, tz, W + .8, .6, W + .8, PALE, 'plaster');
    for (let k = 0; k < 4; k++) {
      const a = k * PI / 2; for (const s of [-1.6, 1.6]) arch(8 + cos(a) * s, 30, tz - sin(a) * s, a, W / 2 + .05, 1.7, 3.6);
      const m = (out) => new T.Matrix4().makeRotationY(a).setPosition(x + 8 + sin(a) * out, ground(x, z) + 26, z + tz + cos(a) * out);
      B.geo(new T.CircleGeometry(1.9, 28), m(W / 2 + .05), SLATE, 'plain'); B.geo(new T.CircleGeometry(1.65, 28), m(W / 2 + .08), WHITE, 'plaster');
      for (const [turn, long] of [[.7, .9], [2.6, 1.35]]) B.geo(new T.PlaneGeometry(.16, long).translate(0, long / 2, 0).rotateZ(-turn), m(W / 2 + .11), DARK, 'plain');
    }
    drum(8, 36.2, tz, 3.9, 3.9, 3, STONE, 'ashlar', 12);
    lathe(8, 39.2, tz, [[4.5, 0], [4.3, .7], [4.15, 2], [3.5, 3.8], [2.2, 5.2], [.7, 6], [.3, 6.4], [.25, 8], [.02, 9]], SLATE, 'bronze');
    for (let k = 0; k < 4; k++) { const a = PI / 4 + k * PI / 2; drum(8 + cos(a) * 4.7, 36.2, tz + sin(a) * 4.7, .7, .65, 2.4, STONE, 'ashlar', 8); drum(8 + cos(a) * 4.7, 38.6, tz + sin(a) * 4.7, .85, .05, 1.9, SLATE, 'bronze', 8); }
  }
}
