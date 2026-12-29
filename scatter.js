// Things that stand in many places: stones, crates, air conditioners, baskets. Each kind is kept once and drawn
// many times. Close to the camera it has every detail; from afar a lighter copy, which there looks the same.
import * as T from './three.js';

const {round, max, abs, hypot} = Math, V = new T.Vector3, S = new T.Vector3, U = new T.Vector3;
const PLACE = new T.Matrix4;
const NEAR = 15, MIDDLE = 42, FAR = 120, ROOFS = 26, ROOFS_FAR = 75;

// a lighter copy: points that share a small cell become one point, and faces that vanish are dropped
export function lighter(g, parts = 11) {
  const P = g.attributes.position, N = g.attributes.normal, tag = g.attributes.aTag, size = new T.Box3().setFromBufferAttribute(P).getSize(new T.Vector3());
  const cell = max(size.x, size.y, size.z) / parts, places = new Map(), points = new Map(), of = [];
  const names = Object.keys(g.attributes), out = Object.fromEntries(names.map((n) => [n, []])), index = [];
  for (let i = 0; i < P.count; i++) {
    const p = [P.getX(i), P.getY(i), P.getZ(i)], n = [N.getX(i), N.getY(i), N.getZ(i)], at = p.map((v) => round(v / cell)).join() + (tag ? '#' + [tag.getX(i), tag.getY(i), tag.getZ(i)] : ''); // limbs that move by themselves stay apart
    const place = places.get(at) || places.set(at, {sum: [0, 0, 0], n: 0}).get(at);
    p.forEach((v, k) => { place.sum[k] += v; }); place.n++;
    const key = at + '|' + n.map((v) => round(v * .9)).join(); // edges stay sharp: a point for every side
    let point = points.get(key);
    if (!point) points.set(key, point = {place, i, id: points.size});
    of.push(point);
  }
  for (const {place, i} of points.values()) for (const n of names) {
    const a = g.attributes[n];
    if (n === 'position') out[n].push(...place.sum.map((v) => v / place.n));
    else for (let k = 0; k < a.itemSize; k++) out[n].push(a.array[i * a.itemSize + k]);
  }
  const I = g.index.array, faces = new Set();
  for (let i = 0; i < I.length; i += 3) {
    const f = [of[I[i]], of[I[i + 1]], of[I[i + 2]]], same = f.map((q) => q.place);
    if (same[0] === same[1] || same[1] === same[2] || same[0] === same[2]) continue;
    const ids = f.map((q) => q.id), key = [...ids].sort((a, b) => a - b).join();
    if (!faces.has(key)) { faces.add(key); index.push(...ids); }
  }
  const h = new T.BufferGeometry();
  for (const n of names) h.setAttribute(n, new T.Float32BufferAttribute(out[n], g.attributes[n].itemSize));
  h.setIndex(index);
  h.keep = true;
  return h;
}

const light = new Map(); // made once, used in every neighbourhood
const lightOf = (g) => light.get(g) || light.set(g, lighter(g)).get(g);
const least = new Map, leastOf = (g) => least.get(g) || least.set(g, lighter(g, 5)).get(g);

// what the camera sees, a little wider: the choice is made only a few times a second
export class Sight {
  look(cam) {
    this.e = cam.matrixWorldInverse.elements.slice();
    const P = cam.projectionMatrix.elements;
    this.wide = 1.25 / P[0]; this.tall = 1.25 / P[5];
  }
  // has the camera turned or moved so much since the last choice that a new one is due?
  old(cam) {
    const a = this.e, b = cam.matrixWorldInverse.elements;
    return !a || abs(a[2] - b[2]) + abs(a[6] - b[6]) + abs(a[10] - b[10]) > .08 || hypot(a[12] - b[12], a[13] - b[13], a[14] - b[14]) > 3;
  }
  has(x, y, z, r) {
    const {e} = this, deep = -(e[2] * x + e[6] * y + e[10] * z + e[14]) + r;
    return deep > 0 && abs(e[0] * x + e[4] * y + e[8] * z + e[12]) < deep * this.wide + r + 1.5 && abs(e[1] * x + e[5] * y + e[9] * z + e[13]) < deep * this.tall + r + 1.5;
  }
}
export const upload = (a, n) => { a.clearUpdateRanges(); a.addUpdateRange(0, n * a.itemSize); a.needsUpdate = true; };

// Trees, cars, tanks on the roofs: one kind, hundreds of places, one draw. Those that the light meets come first, so the
// shadows draw only them; after them all that stand between the left and the right of the picture. How high the camera
// looks does not matter here, so the water can mirror the same ones.
class Grove {
  // `parts` is [[geometry, material]], `at` the matrices
  constructor(parts, at, {colors, shadow = true} = {}) {
    const n = at.length, spots = new T.InstancedBufferAttribute(new Float32Array(n * 16), 16).setUsage(T.DynamicDrawUsage), dye = colors && new T.InstancedBufferAttribute(new Float32Array(n * 3), 3).setUsage(T.DynamicDrawUsage);
    let r = 0;
    for (const [g] of parts) { g.boundingSphere || g.computeBoundingSphere(); r = max(r, g.boundingSphere.center.length() + g.boundingSphere.radius); }
    this.meshes = parts.map(([g, m]) => Object.assign(new T.InstancedMesh(g, m, 0), {
      instanceMatrix: spots, instanceColor: dye || null, castShadow: shadow, receiveShadow: true, frustumCulled: false,
      onBeforeShadow() { this.count = this.lit; }, onAfterShadow() { this.count = this.all; },
    }));
    Object.assign(this, {at: at.map((m) => m.elements.slice()), size: at.map((m) => r * m.getMaxScaleOnAxis()), colors, spots, dye, shadow});
  }
  see(cam, near) {
    const e = cam.matrixWorld.elements, P = cam.projectionMatrix.elements, w = 1 / P[0], h = 1 / P[5], l = hypot(e[8], e[10]) || 1, fx = -e[8] / l, fz = -e[10] / l, [cx, cz] = [e[12], e[14]];
    let wide = 0; // how far to the side the picture reaches, for every metre ahead
    for (const i of [-1, 1]) for (const j of [-1, 1]) {
      const x = -e[8] + i * w * e[0] + j * h * e[4], z = -e[10] + i * w * e[2] + j * h * e[6], ahead = x * fx + z * fz;
      wide = max(wide, ahead > .05 ? abs(x * fz - z * fx) / ahead : 1e4);
    }
    wide = wide * 1.12 + .03;
    const {at, size, colors, spots, dye} = this, slant = hypot(1, wide), rest = [];
    let n = 0;
    const take = (i) => { spots.array.set(at[i], n * 16); dye?.array.set(colors[i], n * 3); n++; };
    for (let i = 0; i < at.length; i++) {
      const m = at[i], r = size[i] + 2, x = m[12] - cx, z = m[14] - cz, ahead = x * fx + z * fz;
      if (this.shadow && near(m[12], m[13], m[14], r)) take(i);
      else if (ahead > -r && ahead < cam.far && abs(x * fz - z * fx) < ahead * wide + r * slant) rest.push(i);
    }
    const lit = n;
    for (const i of rest) take(i);
    upload(spots, n);
    if (dye) upload(dye, n);
    for (const m of this.meshes) { m.lit = lit; m.all = m.count = n; m.visible = n > 0; }
  }
}

// Like things that move by themselves, each a group with the same limbs (pigeons, stones in the water): one draw for every limb
export class Flock {
  constructor(parts, set = {castShadow: true}) { this.parts = parts; this.set = set; this.all = []; }
  add(g, colors) { this.all.push({g, colors}); return g; }
  get meshes() {
    const n = this.all.length, spots = () => new T.InstancedMesh(new T.BufferGeometry, null, n).instanceMatrix.setUsage(T.DynamicDrawUsage);
    return this.drawn ||= this.parts.map(([g, m], i) => Object.assign(new T.InstancedMesh(g, m, 0), {instanceMatrix: spots(), frustumCulled: false, instanceColor: this.all[0].colors ? new T.InstancedBufferAttribute(new Float32Array(n * 3), 3).setUsage(T.DynamicDrawUsage) : null}, this.set));
  }
  draw(sight, r = 1) {
    let n = 0;
    for (const {g, colors} of this.all) {
      const p = g.position;
      if (!g.visible || !sight.has(p.x, p.y, p.z, r)) continue;
      g.updateMatrix();
      this.meshes.forEach((m, i) => {
        const limb = g.children[i];
        limb.updateMatrix();
        m.setMatrixAt(n, PLACE.multiplyMatrices(g.matrix, limb.matrix));
        if (colors) m.instanceColor.array.set(colors[i], n * 3);
      });
      n++;
    }
    for (const m of this.meshes) { m.count = n; m.visible = n > 0; upload(m.instanceMatrix, n); if (m.instanceColor) upload(m.instanceColor, n); }
  }
}

export class Scatter {
  constructor() { this.kinds = {}; this.groves = []; this.age = 0; this.sight = new Sight; }
  // things that stand all over the place and are seen from afar as well: gives back their meshes
  grow(...a) { const o = new Grove(...a); this.groves.push(o); return o.meshes; }
  // `parts` is [[geometry, material or its name]]; `m` where it stands. A kind that brings its own `plain` copy
  // stands on the roofs: beyond the lighter copy it goes on in that one, and never vanishes
  put(key, parts, m, tint = 0xffffff, plain) {
    const kind = this.kinds[key] ||= {parts, plain, ends: plain ? [ROOFS, ROOFS_FAR, Infinity] : [NEAR, MIDDLE, FAR], at: [], tints: []};
    kind.at.push(m.elements.slice());
    kind.tints.push(tint);
  }
  build(mats) {
    // the shadows have copies of their own, hidden while the picture is drawn: they show up when the first thing of all casts its shadow
    const shade = this.shade = new T.Group, first = new T.Mesh(new T.BufferGeometry().setAttribute('position', new T.Float32BufferAttribute(new Float32Array(9), 3)), new T.MeshBasicMaterial({colorWrite: false, depthWrite: false}));
    Object.assign(first, {castShadow: true, frustumCulled: false, onBeforeShadow: () => { shade.visible = true; }});
    this.meshes = [first, shade];
    for (const kind of Object.values(this.kinds)) {
      const n = kind.at.length, dyed = kind.tints.some((c) => c !== 0xffffff), c = new T.Color();
      kind.colors = kind.tints.map((t) => c.set(t).toArray());
      let r = 0;
      for (const [g] of kind.parts) { g.boundingSphere || g.computeBoundingSphere(); r = max(r, g.boundingSphere.center.length() + g.boundingSphere.radius); }
      kind.size = kind.at.map((e) => r * max(hypot(e[0], e[1], e[2]), hypot(e[4], e[5], e[6]), hypot(e[8], e[9], e[10])));
      // every detail, the lighter copy (thin rods and washing would be lost in it), and the plain one
      const lite = kind.parts.map(([g, name]) => [kind.plain && g.index.count < 750 ? g : lightOf(g), name]);
      // small stones by the hundred are only a few points wide from there
      const tiny = lite.some(([g]) => g.index.count > 450) && lite.map(([g, name]) => [g.index.count > 450 ? leastOf(g) : g, name]);
      if (!kind.plain && !tiny) kind.ends = [NEAR, FAR];
      const set = (parts, shadow) => {
        const at = new T.InstancedBufferAttribute(new Float32Array(n * 16), 16).setUsage(T.DynamicDrawUsage);
        const color = shadow ? kind.sets[0].color : dyed ? new T.InstancedBufferAttribute(new Float32Array(n * 3), 3).setUsage(T.DynamicDrawUsage) : null;
        const meshes = parts.map(([g, name]) => Object.assign(new T.InstancedMesh(g, mats[name] || name, 0), {instanceMatrix: at, instanceColor: color, castShadow: shadow, receiveShadow: !shadow, frustumCulled: false}));
        shadow ? shade.add(...meshes) : this.meshes.push(...meshes);
        return {at, color: shadow ? null : color, meshes, n: 0};
      };
      // (their colour is never seen, but with it they need no shaders of their own)
      kind.sets = [kind.parts, lite, kind.plain || tiny].filter(Boolean).map((parts) => set(parts, false));
      kind.shade = set(lite, true);
    }
    return this.meshes;
  }
  // chooses what is drawn, a few times a second: what the camera sees, and what the light of `sun` meets around its target
  see(cam, sun) {
    this.shade.visible = false;
    if (this.age++ % 4 && !this.sight.old(cam)) return;
    this.age = 1;
    const {sight} = this, p = cam.position, box = sun.shadow.camera, half = box.right + 1.5, q = sun.target.position;
    sight.look(cam);
    // the frame of the light: sideways and upwards as it sees them
    const f = V.copy(sun.position).sub(q).normalize(), s = S.set(f.z, 0, -f.x).normalize(), u = U.crossVectors(f, s);
    const near = (x, y, z, r) => { x -= q.x; y -= q.y; z -= q.z; return abs(x * s.x + z * s.z) < half + r && abs(x * u.x + y * u.y + z * u.z) < half + r; };
    for (const o of this.groves) o.see(cam, near);
    for (const {at, colors, size, sets, shade, ends} of Object.values(this.kinds)) {
      for (const k of sets) k.n = 0;
      shade.n = 0;
      for (let i = 0; i < at.length; i++) {
        const e = at[i], r = size[i], far = hypot(e[12] - p.x, e[13] - p.y, e[14] - p.z);
        const level = ends.findIndex((end) => far < end);
        if (level < 0) continue;
        if (level < 2 && near(e[12], e[13], e[14], r)) shade.at.array.set(e, shade.n++ * 16);
        if (!sight.has(e[12], e[13], e[14], r)) continue;
        const k = sets[level];
        k.at.array.set(e, k.n * 16);
        k.color?.array.set(colors[i], k.n * 3);
        k.n++;
      }
      for (const k of [...sets, shade]) {
        upload(k.at, k.n);
        if (k.color) upload(k.color, k.n);
        for (const m of k.meshes) { m.count = k.n; m.visible = k.n > 0; }
      }
    }
  }
}
