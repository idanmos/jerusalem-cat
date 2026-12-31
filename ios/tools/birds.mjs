// birds.mjs : the white dove of the web game (bird.js, every feather of it) -> Data/Places/birds.things. The pigeons: pigeons.py
//   node ios/tools/birds.mjs
// The format is that of tools/bake.cpp (44 bytes a point), packed like the shapes of a course. A wing is kept at every stage of a beat, as the browser keeps it, and the app shows one after the other.
// Its pieces are named <material>.<what>: dove, dove.tucked, dove.reach (legs), beat.<strength>.<stage>.
import fs from 'node:fs';
import {write} from './things.mjs';
const root = new URL('../../', import.meta.url), text = (f) => fs.readFileSync(new URL(f, root), 'utf8');
const T = {...await import('data:text/javascript;base64,' + Buffer.from(text('three.js')).toString('base64')), TextureLoader: class { load() { return {}; } }};
const window = globalThis; window.window = window;
const load = (code) => { (0, eval)(code); return window.__bird; }, bird = load(text('bird.js'));
export const STRENGTHS = [.12, .6, 1.1], STAGES = 16;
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

const {whole, packed} = write(pieces, 'birds');
const size = (re) => pieces.filter((p) => re.test(p.name)).slice(0, 1).map((p) => `${p.name} ${p.p.length} points ${p.ix.length / 3} faces`).join();
console.log(pieces.length, 'pieces,', (whole.length / 1e6).toFixed(1), 'MB open,', (packed.length / 1e6).toFixed(1), 'MB packed;', [/^feather.dove$/, /^plain.dove$/, /beat/].map(size).join('; '));
