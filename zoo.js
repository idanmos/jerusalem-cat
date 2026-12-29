// The Biblical Zoo: fences around the yards, rocks on the lake's islands, and Noah's Ark at the end of the way.
import * as T from './three.js';
import * as K from './kit.js';

const {PI, sin, cos, abs, round} = Math;
const WOOD = [0x8a6440, 0x7a5636, 0x976f47], ARK = [-4150, 4385];

// posts and two rails around every yard, low enough to look over
function fences(B, yards, ground) {
  for (const {x, z, r, kind} of yards) {
    if (kind === 'flamingo') continue;
    const n = round(2 * PI * r / 2.6), at = (i) => { const a = i / n * 2 * PI, px = x + sin(a) * (r + 1), pz = z + cos(a) * (r + 1); return [px, ground(px, pz), pz]; };
    const rails = K.collect(() => {
      for (let i = 0; i < n; i++) {
        const [a, b] = [at(i), at(i + 1)];
        K.beam([a[0], a[1] - .4, a[2]], [a[0], a[1] + 1.3, a[2]], .085, WOOD[i % 3], 5, 6);
        for (const up of [.55, 1.12]) K.beam([a[0], a[1] + up, a[2]], [b[0], b[1] + up, b[2]], .05, WOOD[(i + 1) % 3], 5, 5);
      }
    });
    B.add(rails, 0, 0, 0);
  }
}

// the visitors' centre: a wooden ship of two floors. Its place and size are those of the map, its shape is ours
export function ark(B, ground) {
  const [x, z] = ARK, y = ground(x, z) - .3, turn = -.18, here = new T.Matrix4().makeRotationY(turn).setPosition(x, y, z);
  const LONG = 12, HALF = 4.7, HIGH = 5, ROWS = 11;
  // the side of the ship: u along it -1..1, v from the keel 0..1
  const side = (u, v, s) => { const full = (1 - abs(u) ** 2.7) * (.62 + .38 * Math.sqrt(v)); return [u * (LONG - 1.6 * (1 - v)), v * HIGH + 1.7 * u * u * v, s * (HALF * full + .06)]; };
  // a band of boards from bow to stern between two lines, each a function of u
  const band = (low, high, s, color) => {
    const pos = [], idx = [], N = 28;
    for (let i = 0; i <= N; i++) for (const line of [low, high]) pos.push(...line(i / N * 2 - 1));
    for (let i = 0; i < N; i++) { const a = i * 2; idx.push(...(s > 0 ? [a, a + 2, a + 1, a + 1, a + 2, a + 3] : [a, a + 1, a + 2, a + 1, a + 3, a + 2])); }
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.Float32BufferAttribute(pos, 3));
    g.setIndex(idx);
    g.computeVertexNormals();
    B.geo(g, here, color, 'wood');
  };
  const strip = (v0, v1, s, color, out = 0) => { const line = (v) => (u) => { const [a, b, c] = side(u, v, s); return [a, b, c + s * out]; }; band(line(v0), line(v1), s, color); };
  for (const s of [-1, 1]) {
    for (let j = 0; j < ROWS; j++) strip(j / ROWS, (j + 1.03) / ROWS, s, WOOD[(j * 2 + (s > 0 ? 1 : 0)) % 3], j % 2 * .035);
    strip(.95, 1.07, s, 0x5f4128, .12);
    strip(.5, .54, s, 0x5f4128, .1);
  }
  const box = (px, up, pz, w, h, d, color, kind = 'wood') => B.geo(new T.BoxGeometry(w, h, d), new T.Matrix4().makeTranslation(px, up + h / 2, pz).premultiply(here), color, kind);
  band((u) => side(u, .9, 1), (u) => side(u, .9, -1), 1, 0xa67c50); // the deck
  // the house on the deck, with its windows, and a roof of boards
  const W = 13, D = 5.6, H = 3.1;
  box(0, HIGH - .3, 0, W, H, D, 0x9a7146);
  for (let i = 0; i < 6; i++) for (const s of [-1, 1]) {
    const px = (i - 2.5) * 2.05;
    box(px, HIGH + .75, s * (D / 2 + .02), 1.1, 1.15, .08, 0x5f4128);
    box(px, HIGH + .86, s * (D / 2 + .05), .88, .93, .08, 0x2b3338, 'bronze');
  }
  for (const s of [-1, 1]) {
    const slope = new T.Matrix4().makeRotationX(s * .52).setPosition(0, HIGH + H + .55, s * 1.72);
    B.geo(new T.BoxGeometry(W + 1.4, .18, 4.2), slope.premultiply(here), 0x6d4a2e, 'wood');
  }
  for (const e of [-1, 1]) { // the gables
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.Float32BufferAttribute([e * W / 2, HIGH + H - .3, -D / 2, e * W / 2, HIGH + H - .3, D / 2, e * W / 2, HIGH + H + 1.45, 0], 3));
    g.setIndex(e > 0 ? [0, 2, 1] : [0, 1, 2]);
    g.computeVertexNormals();
    B.geo(g, here, 0x9a7146, 'wood');
  }
  // the way in: a ramp to a door in the side that looks at the square
  box(3.4, .2, HALF + .02, 2.3, 2.7, .3, 0x5f4128);
  box(3.4, .2, HALF + .2, 1.7, 2.35, .1, 0x2b2019, 'bronze');
  const ramp = new T.Matrix4().makeRotationX(.09).setPosition(3.4, .25, HALF + 2.6);
  B.geo(new T.BoxGeometry(2.6, .14, 5), ramp.premultiply(here), 0xa67c50, 'wood');
}

export function zoo(B, yards, ground) {
  fences(B, yards, ground);
  ark(B, ground);
}
