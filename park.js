// The big city park: lawns with a stone curb, picnic tables, and a playground to climb and slide down. And the Knesset on its hill.
import * as T from './three.js';
import * as K from './kit.js';

const {atan, cos, sin, PI, round, max, min} = Math;
const CURB = 0xe4dac4, PLANK = [0xc79a63, 0xbb8d58, 0xd0a56e], PLAY = [0xe04a35, 0x2f7fc1, 0xf2b632, 0x3f9a55], STEEL = 0xc9d0d3, GRASS = 0x86a85c;
const planks = (r, w, len, top, tall = .07, step = .26) => { for (let i = 0, n = round(len / step); i < n; i++) K.box(0, top - tall, (i + .5 - n / 2) * len / n, w, tall, len / n - .02, PLANK[(r() * 3) | 0], 5); };

// ---------- what the cat runs on. Each draws one platform `p` with its top at y ----------
export const PARK_SKINS = {
  // a raised lawn inside a curb of cut stone, with a step to sit on
  lawn(b, p, w, len, y) {
    b.bin().add(K.collect(() => {
      K.box(0, -3.4, 0, w - .1, 3.3, len - .1, 0xd9ccb0, 3);
      K.box(0, -.1, 0, w - .7, .09, len - .7, GRASS, 104);
      for (const s of [-1, 1]) {
        K.box(s * (w / 2 - .2), -.34, 0, .42, .36, len, CURB, 4);
        K.box(0, -.34, s * (len / 2 - .2), w - .84, .36, .42, CURB, 4);
        K.box(s * (w / 2 + .3), -3.4, 0, .62, 2.55, len - .6, 0xdccfb2, 3);
        K.box(s * (w / 2 + .3), -.86, 0, .7, .1, len - .5, CURB, 4);
      }
    }), p.x, y, p.z, p.yaw);
    b.tufts.push(...Array.from({length: round(len * 2.6)}, () => { const [x, z] = b.at((b.r() < .5 ? -1 : 1) * (w / 2 - .6 - b.r() * b.r() * 1.4), (b.r() - .5) * (len - 1.4), p); return [x, y - .04, z, .42 + b.r() * .25]; }));
  },
  // a tower of the playground: painted posts, a deck of planks, and a net to climb
  frame(b, p, w, len, y, o) {
    const {r} = b, first = (r() * 4) | 0, h = o.dy, B = b.bin(), c = (i) => PLAY[(first + i) % 4];
    const pole = (lx, lz, low, high, radius, color) => { const [x, z] = b.at(lx, lz, p); B.geo(new T.CylinderGeometry(radius, radius, high - low, 12), new T.Matrix4().makeTranslation(x, y + (low + high) / 2, z), color, 'paint'); };
    B.add(K.collect(() => {
      planks(r, w, len, 0);
      K.box(0, -.3, 0, w - .2, .22, len - .2, 0x8c9498, 9);
      for (const s of [-1, 1]) for (let i = 0, n = round(len / .5); i < n; i++) K.box(s * (w / 2 - .06), .08, (i + .5 - n / 2) * len / n, .06, .5, .3, c(1 + i % 2), 0);
      // the net, in squares of rope
      for (let i = 0; i <= 8; i++) K.beam([(i / 8 - .5) * (w - .7), -h, len / 2 + .16], [(i / 8 - .5) * (w - .7), 0, len / 2 + .03], .028, 0xd8433a, 6, 6);
      for (let j = 0; j < h / .42; j++) K.beam([-(w - .7) / 2, -j * .42 - .1, len / 2 + .04 + j * .42 / h * .12], [(w - .7) / 2, -j * .42 - .1, len / 2 + .04 + j * .42 / h * .12], .028, 0xd8433a, 6, 6);
      // a panel of play below, for small hands
      for (const s of [-1, 1]) K.box(s * (w / 2 - .1), -h + .5, -len * .18, .06, 1.3, len * .4, c(2), 0);
    }), p.x, y, p.z, p.yaw);
    for (const s of [-1, 1]) for (const e of [-1, 0, 1]) pole(s * (w / 2 - .06), e * (len / 2 - .1), -h - 2, .82, .085, c(0));
    for (const s of [-1, 1]) for (const e of [-1, 0, 1]) { const [x, z] = b.at(s * (w / 2 - .06), e * (len / 2 - .1), p); B.geo(new T.SphereGeometry(.13, 12, 8), new T.Matrix4().makeTranslation(x, y + .86, z), c(2), 'paint'); }
  },
  // a long picnic table with its two benches
  table(b, p, w, len, y) {
    b.bin().add(K.collect(() => {
      for (let i = 0; i < 5; i++) K.box((i - 2) * w / 5, -.08, 0, w / 5 - .025, .08, len, PLANK[i % 3], 5);
      for (const s of [-1, 1]) for (const k of [0, 1]) K.box(s * (w / 2 + .42 + k * .2), -.5, 0, .18, .07, len - .2, PLANK[k], 5);
      for (let i = 0, n = max(2, round(len / 2)); i < n; i++) {
        const z = (i / (n - 1) - .5) * (len - 1);
        K.box(0, -.18, z, w + 1.4 - .5, .1, .1, 0x5e676b, 9);
        for (const s of [-1, 1]) K.beam([s * (w / 2 + .5), -3, z], [s * .25, -.1, z], .05, 0x5e676b, 9, 8);
      }
    }), p.x, y, p.z, p.yaw);
  },
};

// ---------- the ways of the park, added to the level builder ----------
export const parkWays = {
  lawn(gap, len, o = {}) { return this.roof(gap, len, {w: 6.6, skin: 'lawn', ...o}); },
  frame(len, h, o = {}) { return this.climb(len, h, {w: 5.4, skin: 'frame', plain: 1, ...o}); },
  table(gap, len, o = {}) { return this.roof(gap, len, {w: 1.7, skin: 'table', plain: 1, clr: .85, ...o}); },
  // the wide steel slide of the playground
  chute(len, drop) {
    return this.ramp(len, drop, .1, (p) => {
      const B = this.bin(), tilt = new T.Matrix4().makeRotationY(p.yaw).multiply(new T.Matrix4().makeRotationX(-atan(p.slope))), long = len / cos(atan(p.slope));
      const put = (w, h, d, lx, up, color, kind) => { const [x, z] = this.at(lx, 0, p); B.geo(new T.BoxGeometry(w, h, d), tilt.clone().setPosition(x, p.y + up, z), color, kind); };
      put(4.6, .06, long, 0, -.04, STEEL, 'bronze');
      for (const s of [-1, 0, 1]) put(.09, s ? .42 : .1, long, s * 2.34, s ? .12 : .01, s ? 0xe04a35 : 0xf2b632, 'paint');
      for (const e of [-.3, .05]) for (const s of [-1, 1]) { const [x, z] = this.at(s * 1.9, e * len, p), top = p.y + p.slope * e * len - .06; B.geo(new T.CylinderGeometry(.07, .07, 5, 10), new T.Matrix4().makeTranslation(x, top - 2.5, z), 0x2f7fc1, 'paint'); }
    });
  },
};

// ---------- the Knesset: a square house of rose stone, its roof carried by a row of pillars all around ----------
export function knesset(B, ground) {
  const x = -683, z = 922, yaw = .23, wide = 76, deep = 72, tall = 13, y = ground(x, z) - 1, here = new T.Matrix4().makeRotationY(yaw).setPosition(x, y, z);
  const box = (w, h, d, px, up, pz, color, kind = 'ashlar') => B.geo(new T.BoxGeometry(w, h, d), new T.Matrix4().makeTranslation(px, up + h / 2, pz).premultiply(here), color, kind);
  box(wide + 10, 8, deep + 10, 0, -7.6, 0, 0xd9c6a4);
  box(wide - 9, tall, deep - 9, 0, 0, 0, 0xdcb99a);
  box(wide - 8.8, 2.6, deep - 8.8, 0, tall - 3.6, 0, 0x39434a, 'bronze');
  box(wide + 1.5, 1.8, deep + 1.5, 0, tall, 0, 0xe6cfb2, 'plaster');
  box(wide * .5, 2.4, deep * .5, 0, tall + 1.8, 0, 0xdcc4a4, 'plaster');
  for (let i = 0; i < 10; i++) for (const s of [-1, 1]) {
    const a = (i / 9 - .5) * (wide - 1.6), c = (i / 9 - .5) * (deep - 1.6);
    box(1.5, tall, 1.5, a, 0, s * (deep / 2 - .8), 0xe2bfa0);
    if (i && i < 9) box(1.5, tall, 1.5, s * (wide / 2 - .8), 0, c, 0xe2bfa0);
  }
  // the flag in the square before it
  const flag = (h, px, pz) => B.geo(new T.CylinderGeometry(.12, .16, h, 8), new T.Matrix4().makeTranslation(px, h / 2, pz).premultiply(here), 0xd7dcde, 'paint');
  flag(18, wide / 2 + 12, 10);
  box(.06, 2.6, 4, wide / 2 + 12, 15, 12.1, 0xf6f8fa, 'paint');
  for (const up of [15.3, 16.95]) box(.08, .36, 4, wide / 2 + 12, up, 12.1, 0x2a55b8, 'paint');
}
