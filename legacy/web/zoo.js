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

// ---------- the sculpture garden: 23 mosaic animals by Niki de Saint Phalle in the real zoo. Theirs are the bright patches and the
// mirrors; which animals stand here, their shapes and their place on the lawn are ours ----------
const PATCH = [0xd9352b, 0xf4c21f, 0x2467b8, 0x2f9e58, 0xf07f23, 0xf5f1e6, 0x7b3f98, 0x1f1f24, 0xe86aa0];
function sculptures(B, ground, [cx, cz]) {
  let n = 0;
  const tile = () => { n = (n * 5 + 3) % 97; return n % 8 === 0 ? [0xd8e2e6, 'bronze'] : [PATCH[n % PATCH.length], 'paint']; };
  const beast = (dx, dz, yaw, s) => {
    const x = cx + dx, z = cz + dz, here = new T.Matrix4().makeRotationY(yaw).scale(new T.Vector3(s, s, s)).setPosition(x, ground(x, z) - .05, z);
    const put = (g, m, look = tile()) => B.geo(g, m.premultiply(here), ...look);
    const ball = (r, px, py, pz, sx = 1, sy = 1, sz = 1) => { // a ball of patches
      const rows = r > .7 ? 5 : 3, cols = r > .7 ? 8 : 5;
      for (let j = 0; j < rows; j++) for (let i = 0; i < cols; i++) put(new T.SphereGeometry(r, 3, 2, (i + j % 2 / 2) / cols * 2 * PI, 2 * PI / cols, j / rows * PI, PI / rows), new T.Matrix4().makeScale(sx, sy, sz).setPosition(px, py, pz));
    };
    const leg = (px, pz, h, r) => { for (let k = 0; k < 3; k++) put(new T.CylinderGeometry(r, r * 1.05, h / 3, 10), new T.Matrix4().makeTranslation(px, h * (k + .5) / 3, pz)); };
    const curve = (r, thick, px, py, pz, from, long, side = 0) => { const parts = Math.max(3, round(r * long / .45)); for (let k = 0; k < parts; k++) put(new T.TorusGeometry(r, thick, 8, 3, long / parts * 1.02), new T.Matrix4().makeRotationY(side).multiply(new T.Matrix4().makeRotationZ(from + k * long / parts)).setPosition(px, py, pz)); };
    const eyes = (px, py, pz) => { for (const e of [-1, 1]) { put(new T.SphereGeometry(.13, 10, 8), new T.Matrix4().makeTranslation(px * e, py, pz), [0xf8f6ee, 'paint']); put(new T.SphereGeometry(.07, 8, 6), new T.Matrix4().makeTranslation(px * e, py, pz + .1), [0x15151a, 'paint']); } };
    return {ball, leg, curve, eyes};
  };
  { const {ball, leg, curve, eyes} = beast(-5, -3, .5, 1.15); // an elephant
    ball(1.35, 0, 2, 0, .95, .95, 1.25); ball(.85, 0, 2.5, 1.85); for (const e of [-1, 1]) { ball(.8, e * .95, 2.6, 1.5, .8, 1, .2); for (const f of [-1, 1]) leg(e * .7, f * .95, 1.4, .36); }
    curve(.8, .2, 0, 2.2, 2.75, PI * .9, PI * .95, PI / 2); eyes(.36, 2.8, 2.55); }
  { const {ball, curve, eyes} = beast(4.5, -4.5, -.4, 1.1); // a serpent, in and out of the ground
    curve(1.7, .42, -3.2, 0, 0, 0, PI); curve(1.3, .36, -.1, 0, 0, 0, PI); curve(.9, .28, 2.2, 0, 0, 0, PI); ball(.62, -5, .7, 0, 1.2, .8, 1); eyes(.3, 1.1, .4); }
  { const {ball, leg, curve, eyes} = beast(5.5, 3, -.7, 1.1); // a long bird
    ball(1, 0, 2.3, 0, .8, .9, 1.25); for (const e of [-1, 1]) { leg(e * .35, 0, 1.6, .13); ball(.75, e * .8, 2.5, -.1, .25, .75, 1.2); }
    curve(1.3, .22, 0, 2.7, 2.2, PI * .55, PI * .5, -PI / 2); ball(.42, 0, 4, 2.1); ball(.3, 0, 3.9, 2.7, .5, .4, 1.6); eyes(.22, 4.2, 2.4); }
  { const {ball, leg, eyes} = beast(-3.5, 5, .2, 1); // a bear that sits
    ball(1.15, 0, 1.2, 0, 1, 1.15, .95); ball(.75, 0, 2.85, .1); ball(.32, 0, 2.7, .8); for (const e of [-1, 1]) { ball(.27, e * .55, 3.5, 0); ball(.36, e * 1, 1.7, .5, .8, 1.5, .8); ball(.42, e * .7, .4, 1, .9, .8, 1.4); } eyes(.28, 3.05, .72); }
  { const {ball, leg, eyes} = beast(1, .5, .1, 1.25); // a cat, of course
    ball(.95, 0, 1.6, 0, .85, .85, 1.35); ball(.7, 0, 2.5, 1.2); for (const e of [-1, 1]) { ball(.24, e * .42, 3.15, 1.15, .8, 1.5, .5); for (const f of [-1, 1]) leg(e * .5, f * .8, 1.2, .2); } ball(.3, 0, 2.3, -1.4, .5, 2.6, .5); eyes(.27, 2.65, 1.78); }
}

// an aviary: masts along its outline and a net over them
function aviary(B, ground, line, high) {
  const n = line.length, mid = [0, 1].map((k) => line.reduce((s, p) => s + p[k], 0) / n), base = ground(...mid), top = base + high;
  const rod = (a, b, r, color) => K.beam(a, b, r, color, 5, 5);
  B.add(K.collect(() => {
    rod([mid[0], base - 1, mid[1]], [mid[0], top + 3, mid[1]], .14, 0x6d7a70);
    line.forEach(([x0, z0], i) => {
      const [x1, z1] = line[(i + 1) % n], parts = Math.max(1, round(Math.hypot(x1 - x0, z1 - z0) / 4));
      for (let k = 0; k < parts; k++) {
        const at = (t) => [x0 + (x1 - x0) * t, z0 + (z1 - z0) * t], [ax, az] = at(k / parts), [bx, bz] = at((k + 1) / parts);
        rod([ax, ground(ax, az) - .5, az], [ax, top, az], .08, 0x6d7a70); rod([ax, top, az], [mid[0], top + 3, mid[1]], .025, 0x7d8a80);
        const ga = ground(ax, az), gb = ground(bx, bz); for (let t = 0; t < 1; t += 1 / high) rod([ax, ga + (top - ga) * t, az], [bx, gb + (top - gb) * t, bz], .018, 0x8b978d);
        for (let c = 1; c < 4; c++) { const [px, pz] = at((k + c / 4) / parts); rod([px, ground(px, pz), pz], [px, top, pz], .015, 0x8b978d); }
      }
    });
  }), 0, 0, 0);
  for (let i = 0; i < 9; i++) { // bright birds along the ropes; the trees inside come with those of the park
    const p = line[i * 5 % n], t = .3 + (i * 37 % 60) / 100;
    B.geo(new T.SphereGeometry(.16, 8, 6), new T.Matrix4().makeScale(1, 1, 1.8).setPosition(mid[0] + (p[0] - mid[0]) * t, top + 3.12 - 3 * t, mid[1] + (p[1] - mid[1]) * t), PATCH[i % 5], 'paint');
  }
}

export function gardens(B, ground, {beasts, tropical, lories}) {
  sculptures(B, ground, beasts);
  aviary(B, ground, tropical, 9);
  aviary(B, ground, lories, 7);
}
