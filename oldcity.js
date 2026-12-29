// The Old City inside the walls: the plastered roofs of the covered markets, and the towers and domes around them.
import * as T from './three.js';
import * as K from './kit.js';

const {sin, cos, PI, round, max} = Math;
const PLASTER = [0xefe6d3, 0xe8dcc4, 0xf3ecdc], STONE = 0xe2d3ae, LEAD = 0x6b7478;

// ---------- the roof over a market lane: low vaults on both sides, a gutter between them and the way ----------
export function souk(b, p, w, len, y, o) {
  const B = b.bin(), {r} = b, G = b.gy - y - 1, tint = PLASTER[Math.floor(r() * 3)], wide = w + 5.2;
  const at = (x, up, z) => { const [a, c] = b.at(x, z, p); return new T.Matrix4().makeRotationY(p.yaw).setPosition(a, y + up, c); };
  const bays = max(2, round(len / 3.3)), bay = len / bays;
  B.add(K.collect(() => {
    K.box(0, G, 0, w, -G - .3, len, 0xe4d6b8, 2);
    K.box(0, -.3, 0, w + .1, .3, len, tint, 4);
    if (!o.climb) for (const s of [-1, 1]) {
      K.box(s * (w + 2.6) / 2, G, 0, 2.6, -G - .9, len - .1, 0xddcdac, 2);
      K.box(s * (wide / 2 - .08), -.95, 0, .3, .5, len - .1, tint, 4);
      K.box(s * (w / 2 - .1), 0, 0, .2, .14, len, tint, 4);
    }
  }), p.x, y, p.z, p.yaw);
  // the front: the tall arch over the lane, with the dark of the market behind it
  if (!o.climb) {
    B.geo(new T.CircleGeometry(1.7, 20, 0, PI), at(0, -3.1, len / 2 + .05), 0xcbb98f, 'ashlar');
    B.geo(new T.CircleGeometry(1.42, 20, 0, PI), at(0, -3.1, len / 2 + .08), 0x1c1712, 'plain');
    B.geo(new T.PlaneGeometry(2.84, 4), at(0, -5.1, len / 2 + .08), 0x1c1712, 'plain');
  } else b.ivy(p, len / 2 + .04, y, o.dy);
  // vaults, each open to the sky by a small shaft
  if (!o.climb) for (const s of [-1, 1]) for (let i = 0; i < bays; i++) {
    const z = (i + .5) * bay - len / 2, x = s * (w / 2 + 1.25);
    B.geo(new T.SphereGeometry(1.24, 18, 8, 0, 2 * PI, 0, PI / 2), at(x, -.92, z).multiply(new T.Matrix4().makeScale(1, .8, bay / 2.6)), tint, 'plaster');
    if ((i + (s > 0)) % 2 === 0) { // a skylight under an angular tin roof
      B.geo(new T.BoxGeometry(.9, .5, 1.3), at(x, .14, z), 0x3a3f42, 'plain');
      for (const k of [-1, 1]) B.geo(new T.BoxGeometry(.78, .05, 1.6), at(x + k * .32, .56, z).multiply(new T.Matrix4().makeRotationZ(-k * .62)), 0xc4cacb, 'paint');
    } else B.geo(new T.BoxGeometry(.5, .42, .5), at(x, .2, z), tint, 'plaster'), B.geo(new T.BoxGeometry(.34, .03, .34), at(x, .42, z), 0x2a2620, 'plain');
  }
}

// ---------- what rises over the roofs, each at its place on the map. `ground(x, z)` is the height there ----------
const TOWERS = [
  {x: 1678, z: 770, half: 3.3, tall: 42, cap: 5.4, tint: 0xf6f0e0, openings: 2},     // the Redeemer, 48 metres
  {x: 1616, z: 760, half: 2, tall: 23, cap: 2.4, tint: 0xe6d8b6, gallery: true},    // the minaret of Omar
  {x: 1606, z: 655, half: 2, tall: 24, cap: 2.4, tint: 0xe6d8b6, gallery: true},    // the minaret of al-Khanqah
];
export function towers(B, ground) {
  for (const {x, z, half, tall, cap, tint, openings = 0, gallery} of TOWERS) {
    const y = ground(x, z), put = (geo, dx, up, dz, color, kind, yaw = 0) => B.geo(geo, new T.Matrix4().makeRotationY(yaw).setPosition(x + dx, y + up, z + dz), color, kind);
    const block = (w, h, up, color = tint) => put(new T.BoxGeometry(w, h, w), 0, up + h / 2, 0, color, 'ashlar');
    block(half * 2, tall, 0);
    for (let up = tall * .4; up < tall; up += tall * .2) block(half * 2 + .4, .4, up, 0xf6efdf);
    block(half * 2 + 1, .6, tall, 0xf6efdf);
    for (let i = 0; i < 4; i++) {
      const a = i * PI / 2, out = half + .04;
      for (let k = 0; k < max(1, openings); k++) {
        const side = openings ? (k - .5) * half * .9 : 0, w = half * .28, up = tall - half * 1.9, [dx, dz] = [sin(a) * out + cos(a) * side, cos(a) * out - sin(a) * side];
        put(new T.PlaneGeometry(w * 2, half * 1.1), dx, up, dz, 0x2b2822, 'plain', a);
        put(new T.CircleGeometry(w, 12, 0, PI), dx, up + half * .55, dz, 0x2b2822, 'plain', a);
      }
    }
    if (gallery) {
      put(new T.CylinderGeometry(half * .6, half * .66, 4, 12), 0, tall + 2.4, 0, tint, 'ashlar');
      put(new T.SphereGeometry(half * .68, 16, 8, 0, 2 * PI, 0, PI / 2), 0, tall + 4.4, 0, LEAD, 'plaster');
    } else put(new T.ConeGeometry(half * 1.34, cap, 4), 0, tall + .6 + cap / 2, 0, LEAD, 'bronze', PI / 4);
  }
}

// the domes of the churches: the Holy Sepulchre with its cut bell tower, the Redeemer, and John the Baptist by David Street
export function domes(B, ground) {
  const from = (x, z) => (geo, dx, up, dz, color, kind, tall = 1) => B.geo(geo, new T.Matrix4().makeScale(1, tall, 1).setPosition(x + dx, ground(x, z) + up, z + dz), color, kind);
  const dome = (put, dx, dz, radius, base, top, color, tall = .8) => { // on a drum with windows, a cross above
    put(new T.CylinderGeometry(radius, radius, top - base, 28), dx, (base + top) / 2, dz, STONE, 'ashlar');
    put(new T.CylinderGeometry(radius + .45, radius + .45, .5, 28), dx, top, dz, 0xf3e8cf, 'plaster');
    for (let i = 0; i < 12; i++) { const a = i * PI / 6 + .2; put(new T.PlaneGeometry(radius * .16, (top - base) * .4).rotateY(a), dx + sin(a) * (radius + .06), top - (top - base) * .32, dz + cos(a) * (radius + .06), 0x2b2822, 'plain'); }
    put(new T.SphereGeometry(radius, 32, 14, 0, 2 * PI, 0, PI / 2), dx, top + .2, dz, color, 'bronze', tall);
    for (let i = 0; i < 16; i++) put(new T.TorusGeometry(radius + .03, .09, 4, 14, PI / 2).rotateY(i * PI / 8), dx, top + .2, dz, 0x59626a, 'bronze', tall);
    const up = top + .2 + radius * tall, s = radius * .3;
    put(new T.CylinderGeometry(radius * .13, radius * .15, s * .5, 14), dx, up + s * .2, dz, color, 'bronze');
    put(new T.BoxGeometry(.14, s, .14), dx, up + s, dz, 0xffc24a, 'gold'); put(new T.BoxGeometry(s * .55, .14, .14), dx, up + s * 1.12, dz, 0xffc24a, 'gold');
  };
  const holy = from(1604, 704);
  dome(holy, 0, 0, 10.4, 0, 22.5, 0x858d92); dome(holy, 26, -1, 5.8, 0, 21, 0xaab0b2, .95);
  const bells = from(1608, 728), W = 9; // the bell tower, 30 metres by the map: its upper floors were lost in 1545 and 1719
  bells(new T.BoxGeometry(W, 30, W), 0, 15, 0, STONE, 'ashlar');
  for (const up of [12, 20, 29.8]) bells(new T.BoxGeometry(W + .7, .5, W + .7), 0, up, 0, 0xf3e8cf, 'plaster');
  for (let i = 0; i < 4; i++) for (const k of [-1.9, 1.9]) {
    const a = i * PI / 2, out = W / 2 + .05, dx = sin(a) * out + cos(a) * k, dz = cos(a) * out - sin(a) * k;
    bells(new T.PlaneGeometry(1.9, 4.8).rotateY(a), dx, 24, dz, 0x2b2822, 'plain'); bells(new T.CircleGeometry(.95, 12, 0, PI).rotateY(a), dx, 26.4, dz, 0x2b2822, 'plain');
  }
  dome(from(1704, 766), 0, 0, 4.2, 10, 20, 0x5d666b);
  dome(from(1609, 864), 0, 0, 4.6, 6, 12, 0xc3c9cb);
}
