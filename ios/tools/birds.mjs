// birds.mjs : the white dove of the web game (bird.js, every feather of it) and, from the same bones, the pigeons of the roofs -> Data/Places/birds.things
//   node ios/tools/birds.mjs
// The format is that of tools/bake.cpp (44 bytes a point), packed like the shapes of a course. A wing is kept at every stage of a beat, as the browser keeps it, and the app shows one after the other.
// Its pieces are named <material>.<what>: dove, dove.tucked, dove.reach (legs), beat.<strength>.<stage>; and for each coat of the pigeons: stand.<coat>, fly.<coat>, flap.<coat>.<stage>, with legs for all of them
import fs from 'node:fs';
import zlib from 'node:zlib';
const root = new URL('../../', import.meta.url), text = (f) => fs.readFileSync(new URL(f, root), 'utf8');
const T = {...await import('data:text/javascript;base64,' + Buffer.from(text('three.js')).toString('base64')), TextureLoader: class { load() { return {}; } }};
const window = globalThis; window.window = window;
const load = (code) => { (0, eval)(code); return window.__bird; }, bird = load(text('bird.js'));
// a pigeon is small on the screen, and there are twenty: a third of the body's feathers, each as much larger
const FEWER = [['r < 19; r++) { const s = 0.09 + r * 0.044', 'r < 10; r++) { const s = 0.17 + r * 0.075'], ['Math.PI / 0.043)', 'Math.PI / 0.075)'], ['(back ? 0.088 : 0.1)', '(back ? 0.15 : 0.16)'], ['back ? 0.07 : 0.06', 'back ? 0.12 : 0.105'],
  ['r < 5; r++) for (let k = 0; k < 40', 'r < 0; r++) for (let k = 0; k < 40'], ['i < 90', 'i < 30'], ['r < 9; r++) for (let k = 0; k < 15 - r', 'r < 0; r++) for (let k = 0; k < 15 - r'],
  ['(0.75 + 0.5 * Math.min(1, s * 1.6))', '(1.1 - 0.45 * s)'], ['0.011, 0.006); } }', '0.004, 0); } }'], ['v - N[q] * 0.004', 'v - N[q] * 0.007'], ['(rnd() - 0.5) * 0.12)', '0)']]; // and they lie close: no loose ends at the back, and smooth legs;
const plain = load(FEWER.reduce((t, [a, b]) => { if (t.split(a).length !== 2) throw Error('bird.js has changed: ' + a); return t.replace(a, b); }, text('bird.js')));
export const STRENGTHS = [.12, .6, 1.1], STAGES = 16, FLAPS = 10;
const S0 = {x: 0, y: 0, z: 0, h: 0, pitch: 0, bank: 0, v: 9, beat: 0, ph: 0, fold: 0, legs: 0, brake: .1, stand: 0, raise: 0, walk: 0, stride: 0, crouch: 0};
const {max, min, hypot, round, sqrt, PI} = Math, mix = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k), step = (a, b, v) => { const t = max(0, min(1, (v - a) / (b - a))); return t * t * (3 - 2 * t); };

const pieces = [];
// a heap of points: put(place, normal, uv, colour) and faces
const heap = () => ({p: [], n: [], uv: [], c: [], ix: []});
const keep = (name, h) => { if (h.ix.length) pieces.push({name, ...h}); };

/// A mesh of the bird as it stands now. `cells`: how fine it stays, for a bird that is never close
function solid(to, mesh, paint, cells, bend = (p) => p) {
  mesh.updateWorldMatrix(true, false);
  const g = mesh.geometry, P = g.attributes.position, N = g.attributes.normal, U = g.attributes.uv, C = g.attributes.color, m = mesh.matrixWorld, turn = new T.Matrix3().getNormalMatrix(m), v = new T.Vector3(), first = to.p.length, own = new Map(), of = [];
  for (let i = 0; i < P.count; i++) {
    const p = bend(v.fromBufferAttribute(P, i).applyMatrix4(m).toArray()), n = v.fromBufferAttribute(N, i).applyMatrix3(turn).normalize().toArray(), c = C ? [C.getX(i), C.getY(i), C.getZ(i)] : [1, 1, 1];
    const key = cells ? p.map((q) => round(q * cells)).join() + '|' + n.map((q) => round(q * .9)).join() : i;
    if (!own.has(key)) { own.set(key, to.p.length); to.p.push(p); to.n.push(n); to.uv.push(U ? [U.getX(i), 1 - U.getY(i)] : [0, 0]); to.c.push(paint ? paint(c, p) : c); }
    of.push(own.get(key));
  }
  const ix = g.index.array;
  for (let i = 0; i < ix.length; i += 3) { const [a, b, c] = [of[ix[i]], of[ix[i + 1]], of[ix[i + 2]]]; if (a !== b && b !== c && a !== c) to.ix.push(a, b, c); }
}
/// Its loose feathers: each is one flat strip with ROWS rows instead of seven
function loose(to, B, which, paint, ROWS, bend = (p) => p) {
  for (const [kind, set] of Object.entries(B.sets)) {
    const g = set.geometry, P = g.attributes.position, N = g.attributes.normal, U = g.attributes.uv, m = new T.Matrix4(), v = new T.Vector3(), c = new T.Color();
    for (const f of B.feathers) {
      if (f.set !== set || !which(f)) continue;
      m.fromArray(set.instanceMatrix.array, f.i); set.getColorAt(f.i / 16, c);
      const turn = new T.Matrix3().getNormalMatrix(m), first = to.p.length;
      for (const r of ROWS) for (let k = 0; k < 3; k++) {
        const i = r * 3 + k, n = v.fromBufferAttribute(N, i).applyMatrix3(turn).normalize().toArray();
        to.p.push(bend(v.fromBufferAttribute(P, i).applyMatrix4(m).toArray(), f)); to.n.push(n); to.uv.push([U.getX(i), 1 - U.getY(i)]); to.c.push(paint ? paint(c.toArray(), f, r / 6) : c.toArray());
      }
      for (let r = 0; r + 1 < ROWS.length; r++) for (const k of [0, 1]) { const a = first + r * 3 + k; to.ix.push(a, a + 3, a + 1, a + 1, a + 3, a + 4); }
    }
  }
}
const isDown = (m) => m.isMesh && !m.isInstancedMesh && !!m.material.map, isHorn = (m) => m.isMesh && !m.isInstancedMesh && !m.material.map;
const meshes = (o) => { const a = []; o.traverse((m) => a.push(m)); return a; };
const tail = (f) => f.tail != null, right = (f) => f.s > 0 && !f.under;

// ---- the dove
let B, legs, arms, still, maker;
const make = (by) => { maker = by; B = by.build(T); B.head.scale.setScalar(1.18); pose({}); legs = new Set(B.legs.flatMap(meshes)); arms = new Set(B.arms); still = meshes(B).filter((m) => !legs.has(m) && !arms.has(m)); };
const pose = (o) => { B.shown = null; maker.pose(B, {...S0, ...o}, 0); B.position.set(0, 0, 0); B.rotation.set(0, 0, 0); B.updateMatrixWorld(true); };
make(bird);
{ const down = heap(), horn = heap(); for (const m of still) isDown(m) ? solid(down, m) : isHorn(m) && solid(horn, m); loose(down, B, tail, null, [0, 2, 4, 6]); keep('feather.dove', down); keep('plain.dove', horn); }
for (const [name, l] of [['tucked', 0], ['reach', .75]]) { pose({legs: l}); const down = heap(), horn = heap(); for (const m of legs) isDown(m) ? solid(down, m, null, 60) : isHorn(m) && solid(horn, m); keep('feather.dove.' + name, down); keep('plain.dove.' + name, horn); }
STRENGTHS.forEach((beat, i) => { for (let s = 0; s < STAGES; s++) { pose({beat, ph: s / STAGES * 2 * PI}); const w = heap(); solid(w, B.arms[1]); loose(w, B, right, null, [0, 3, 6]); keep(`feather.beat.${i}.${s}`, w); } });

// ---- the pigeons: grey, with a dark head, a neck that shines green and purple, two bars on the wing and a dark end to the tail
const COATS = [{body: [.285, .295, .32], wing: [.44, .45, .47], bar: [.03, .03, .035], neck: [.075, .125, .115]}, {body: [.16, .163, .175], wing: [.18, .18, .185], bar: [.03, .03, .035], neck: [.09, .085, .115]}, {body: [.33, .275, .235], wing: [.50, .43, .36], bar: [.15, .08, .055], neck: [.15, .115, .11]}];
make(plain);
const SHORT = ([x, y, z]) => [x * .9, -.06 + (y + .06) * .68, z]; // a pigeon's legs are shorter than those of the first game's bird
const FEET = {stand: .74, fold: 1, legs: 1, brake: .22}, ROOF = ([x, y, z], f) => tail(f) ? [x * .72, y - Math.abs(x) * .22 * step(.3, .5, z), z] : [x, y, z]; // the tail is arched like a roof, not a plate
const loud = (c) => (c[0] + c[1] + c[2]) / 3;
COATS.forEach((coat, k) => {
  const skin = (c, p) => { const neck = step(-.17, -.32, p[2] - max(0, p[1]) * .4), shine = .5 + .5 * Math.sin(p[1] * 38 + p[2] * 22), head = step(.4, .5, hypot(p[1] * (p[1] > .1 ? 1.15 : .3), p[2])); let q = mix(coat.body, mix(coat.neck, coat.neck.map((v, i) => v * [1.35, .8, 1.3][i]), shine), neck); q = mix(q, coat.body.map((v) => v * .62), head); return q.map((v) => v * min(1.1, loud(c))); };
  const plume = (c, f, t) => { // t: from the root to the tip
    const l = loud(c); if (tail(f)) return mix(coat.body, coat.bar, step(.68, .78, t)).map((v) => v * l);
    const far = f.on[2] + f.on[3], bar = f.len > .15 && f.len < .2 && f.over < .03 && f.over > .02 || f.vane && f.len > .25 && f.len < .36 && far < .75; // the bars: the ends of two rows
    const own = f.root ? mix(coat.wing, coat.bar, .55) : coat.wing; return mix(own, coat.bar, bar ? step(.55, .7, t) * .95 : 0).map((v) => v * l * (f.root ? 1 - .3 * t : 1));
  };
  const some = (f) => right(f) && !(f.on[0] + f.on[1] > .3 && f.len < .1 && f.i / 16 % 2), fly = heap();
  pose({}); for (const m of still) if (isDown(m)) solid(fly, m, skin, 34); loose(fly, B, tail, plume, [0, 2, 4, 6], ROOF); keep('feather.fly.' + k, fly);
  for (let s = 0; s < FLAPS; s++) { pose({beat: 1.1, ph: s / FLAPS * 2 * PI}); const w = heap(); solid(w, B.arms[1], () => mix(coat.wing, coat.body, .7), 34); loose(w, B, some, plume, [0, 4, 6]); keep(`feather.flap.${k}.${s}`, w); }
  // on its feet: the body rises, the neck stands, and the wings lie along the back
  pose(FEET); const stand = heap(); for (const m of [...still, ...arms, ...legs]) if (isDown(m)) solid(stand, m, skin, 34, legs.has(m) ? SHORT : undefined); loose(stand, B, (f) => tail(f) || !f.under, plume, [0, 2, 4, 6], ROOF); keep('feather.stand.' + k, stand);
});
pose(FEET); { const horn = heap(); for (const m of still) if (isHorn(m)) solid(horn, m, null, 90); keep('plain.stand', horn); const l = heap(); for (const m of legs) if (isHorn(m)) solid(l, m, null, 60, SHORT); keep('plain.legs', l); }
pose({}); { const horn = heap(); for (const m of still) if (isHorn(m)) solid(horn, m, null, 90); keep('plain.fly', horn); }

// ---- the file
const heads = [], points = [], index = []; let v0 = 0, i0 = 0;
for (const q of pieces) {
  const n = q.p.length, b = Buffer.alloc(n * 44), h = Buffer.alloc(64), low = [1e9, 1e9, 1e9], high = [-1e9, -1e9, -1e9];
  q.p.forEach((p, i) => {
    const N = q.n[i], o = i * 44, a = Math.abs(N[1]) > .9 ? [1, 0, 0] : [0, 1, 0], x = [a[1] * N[2] - a[2] * N[1], a[2] * N[0] - a[0] * N[2], a[0] * N[1] - a[1] * N[0]], l = hypot(...x) || 1, t = x.map((v) => v / l), u = [N[1] * t[2] - N[2] * t[1], N[2] * t[0] - N[0] * t[2], N[0] * t[1] - N[1] * t[0]];
    for (let k = 0; k < 3; k++) { b.writeFloatLE(p[k], o + k * 4); low[k] = min(low[k], p[k]); high[k] = max(high[k], p[k]); [N, t, u].forEach((d, j) => b.writeInt8(max(-127, min(127, round(d[k] * 127))), o + 12 + j * 4 + k)); b[o + 32 + k] = round(sqrt(max(0, min(1, q.c[i][k]))) * 255); }
    b.writeInt8(127, o + 15); b.writeFloatLE(q.uv[i][0], o + 24); b.writeFloatLE(q.uv[i][1], o + 28); b[o + 35] = 255;
  });
  h.write(q.name); [v0, n, i0, q.ix.length].forEach((v, k) => h.writeUInt32LE(v, 24 + k * 4)); [...low, ...high].forEach((v, k) => h.writeFloatLE(v, 40 + k * 4));
  heads.push(h); points.push(b); index.push(Buffer.from(new Uint32Array(q.ix).buffer)); v0 += n; i0 += q.ix.length;
}
const count = Buffer.alloc(8); count.write('CAT1'); count.writeUInt32LE(pieces.length, 4);
const whole = Buffer.concat([count, ...heads, ...points, ...index]), packed = zlib.deflateRawSync(whole, {level: 9});
fs.writeFileSync(new URL('ios/Data/Places/birds.things', root), packed);
const size = (re) => pieces.filter((p) => re.test(p.name)).slice(0, 1).map((p) => `${p.name} ${p.p.length} points ${p.ix.length / 3} faces`).join();
console.log(pieces.length, 'pieces,', (whole.length / 1e6).toFixed(1), 'MB open,', (packed.length / 1e6).toFixed(1), 'MB packed;', [/^feather.dove$/, /^plain.dove$/, /beat/, /fly/, /flap/, /feather.stand/, /legs/].map(size).join('; '));
