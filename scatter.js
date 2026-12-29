// Things that stand in many places: stones, crates, air conditioners, baskets. Each kind is kept once and drawn
// many times. Close to the camera it has every detail; from afar a lighter copy, which there looks the same.
import * as T from './three.js';

const {floor, round, max, hypot} = Math;
const NEAR = 15, FAR = 120, BEHIND = -14, ROOFS = 26, ROOFS_FAR = 75;

// a lighter copy: points that share a small cell become one point, and faces that vanish are dropped
export function lighter(g, parts = 11) {
  const P = g.attributes.position, N = g.attributes.normal, size = new T.Box3().setFromBufferAttribute(P).getSize(new T.Vector3());
  const cell = max(size.x, size.y, size.z) / parts, places = new Map(), points = new Map(), of = [];
  const names = Object.keys(g.attributes), out = Object.fromEntries(names.map((n) => [n, []])), index = [];
  for (let i = 0; i < P.count; i++) {
    const p = [P.getX(i), P.getY(i), P.getZ(i)], n = [N.getX(i), N.getY(i), N.getZ(i)], at = p.map((v) => round(v / cell)).join();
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

export class Scatter {
  constructor() { this.kinds = {}; this.age = 0; }
  // `parts` is [[geometry, material or its name]]; `m` where it stands. A kind that brings its own `plain` copy
  // stands on the roofs: beyond the lighter copy it goes on in that one, and never vanishes
  put(key, parts, m, tint = 0xffffff, plain) {
    const kind = this.kinds[key] ||= {parts, plain, ends: plain ? [ROOFS, ROOFS_FAR, Infinity] : [NEAR, FAR], at: [], tints: []};
    kind.at.push(m.elements.slice());
    kind.tints.push(tint);
  }
  build(mats) {
    this.meshes = [];
    for (const kind of Object.values(this.kinds)) {
      const n = kind.at.length, dyed = kind.tints.some((c) => c !== 0xffffff), c = new T.Color();
      kind.colors = kind.tints.map((t) => c.set(t).toArray());
      // every detail, the lighter copy (thin rods and washing would be lost in it), and the plain one
      kind.sets = [kind.parts, kind.parts.map(([g, name]) => [kind.plain && g.index.count < 750 ? g : lightOf(g), name]), kind.plain].filter(Boolean).map((parts, i) => {
        const at = new T.InstancedBufferAttribute(new Float32Array(n * 16), 16).setUsage(T.DynamicDrawUsage);
        const color = dyed ? new T.InstancedBufferAttribute(new Float32Array(n * 3), 3).setUsage(T.DynamicDrawUsage) : null;
        const meshes = parts.map(([g, name]) => Object.assign(new T.InstancedMesh(g, mats[name] || name, 0), {instanceMatrix: at, instanceColor: color, castShadow: i < 2, receiveShadow: true, frustumCulled: false}));
        this.meshes.push(...meshes);
        return {at, color, meshes, n: 0};
      });
    }
    return this.meshes;
  }
  // chooses what is drawn, a few times a second
  see(cam) {
    if (this.age++ % 4) return;
    const p = cam.position, d = cam.getWorldDirection(new T.Vector3());
    for (const {at, colors, sets, ends} of Object.values(this.kinds)) {
      for (const s of sets) s.n = 0;
      at.forEach((e, i) => {
        const x = e[12] - p.x, y = e[13] - p.y, z = e[14] - p.z, far = hypot(x, y, z);
        if (x * d.x + z * d.z < BEHIND) return;
        const s = sets[ends.findIndex((end) => far < end)];
        if (!s) return;
        s.at.array.set(e, s.n * 16);
        s.color?.array.set(colors[i], s.n * 3);
        s.n++;
      });
      for (const s of sets) {
        for (const a of [s.at, s.color]) if (a) { a.clearUpdateRanges(); a.addUpdateRange(0, s.n * a.itemSize); a.needsUpdate = true; }
        for (const m of s.meshes) { m.count = s.n; m.visible = s.n > 0; }
      }
    }
  }
}
