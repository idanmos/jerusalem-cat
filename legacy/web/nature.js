// The open country: terraces of field stone, boardwalks, a bird hide, fallen trunks, water, grass and reeds.
import * as T from './three.js';
import * as K from './kit.js';
import {M, Water, live} from './gfx.js';
import {inside, polyIn} from './city.js';
import {rng} from './world.js';
import {Sight, upload} from './scatter.js';
import {souk} from './oldcity.js';
import {mishkenot} from './moshe.js';
import {PARK_SKINS} from './park.js';

const {sin, cos, PI, hypot, min, max, floor, round, abs, atan2} = Math;
const WOOD = 0x9a7450, PLANK = [0xb08a62, 0xa57f58, 0xba966e, 0x9c7750], FIELD = [0xe2d3b0, 0xd4c39c, 0xeadcbc];

// ---------- what the cat runs on. Each draws one platform `p` with its top at y ----------
export const SKINS = {
  souk, mishkenot,
  ...PARK_SKINS,
  // an old farming terrace: a wall of field stones, filled with earth
  terrace(b, p, w, len, y) {
    const B = b.bin(), {r} = b, deep = 3.4;
    B.add(K.collect(() => {
      K.box(0, -deep, 0, w - .5, deep - .06, len - .5, 0xd8c8a2, 3);
      K.box(0, -.08, 0, w - .4, .07, len - .4, 0x93a86c, 104);
    }), p.x, y, p.z, p.yaw);
    // one course of stones on the rim, and a rougher one half way down
    const stone = (lx, lz, drop, yaw, size) => { const [x, z] = b.at(lx, lz, p); B.scan('r4', x, y - drop, z, p.yaw + yaw + (r() - .5) * .5 + (r() < .5 ? PI : 0), size, FIELD[floor(r() * 3)], 0, .95 + r() * .4); };
    const side = (long, put) => { for (const [drop, size, step] of [[.12, .66, .74], [.62, .9, 1.25]]) for (let a = -long / 2 + step / 2; a < long / 2; a += step * (.9 + r() * .2)) put(a, drop, size * (.85 + r() * .35)); };
    for (const s of [-1, 1]) {
      side(len, (a, drop, size) => stone(s * (w / 2 - .22 + drop * .2), a, drop, 0, size));
      side(w - .5, (a, drop, size) => stone(a, s * (len / 2 - .2 + drop * .15), drop, PI / 2, size));
    }
    b.tufts.push(...Array.from({length: round(len * 3.4)}, () => { const s = r() < .5 ? -1 : 1, [x, z] = b.at(s * (w / 2 - .3 - r() * r() * 1.5), (r() - .5) * (len - .6), p); return [x, y - .03, z, .55 + r() * .4]; }));
  },
  // a boardwalk on posts, with a rail of rope on both sides
  deck(b, p, w, len, y, o) {
    const B = b.bin(), {r} = b, n = round(len / .24);
    B.add(K.collect(() => {
      for (let i = 0; i < n; i++) K.box((r() - .5) * .05, -.07, (i + .5 - n / 2) * len / n, w, .07, len / n - .025, PLANK[floor(r() * 4)], 5);
      for (const s of [-1, 1]) K.box(s * (w / 2 - .3), -.27, 0, .14, .2, len, WOOD, 5);
      for (let i = 0, m = max(1, round(len / 2.6)); i <= m; i++) for (const s of [-1, 1]) {
        const z = (i / m - .5) * (len - .3);
        K.box(s * (w / 2 + .04), -3, z, .15, !o.rail ? 2.95 : 3.75, .15, WOOD, 5);
      }
      if (o.rail) for (const s of [-1, 1]) for (const h of [.36, .66]) K.beam([s * (w / 2 + .04), h, -len / 2 + .15], [s * (w / 2 + .04), h, len / 2 - .15], .022, 0xcbb58a, 6, 6);
    }), p.x, y, p.z, p.yaw);
  },
  // a hide for watching birds: a cabin of planks with long slits
  hide(b, p, w, len, y, o) {
    const B = b.bin(), {r} = b, h = o.rise + 1.6;
    B.add(K.collect(() => {
      for (let i = 0, n = round(len / .3); i < n; i++) K.box(0, -.08, (i + .5 - n / 2) * len / n, w + .5, .08, len / n - .02, PLANK[floor(r() * 4)], 5);
      K.box(0, -.26, 0, w + .2, .18, len - .1, WOOD, 5);
      for (let k = 0; k * .22 < h - .3; k++) {
        const t = -.3 - k * .22, slit = t < -.75 && t > -1.25;
        if (!slit) { for (const s of [-1, 1]) { K.box(s * (w / 2 - .05), t - .2, 0, .06, .205, len - .3, PLANK[floor(r() * 4)], 5); K.box(0, t - .2, s * (len / 2 - .15), w - .1, .205, .06, PLANK[floor(r() * 4)], 5); } }
      }
      K.box(0, -h, 0, w - .3, h - .4, len - .5, 0x241a12, 0);
    }), p.x, y, p.z, p.yaw);
  },
};

// ---------- the ways of the valley, added to the level builder ----------
export const paths = {
  terrace(gap, len, o = {}) { return this.roof(gap, len, {w: 6.4, skin: 'terrace', ...o}); },
  deck(gap, len, o = {}) { return this.roof(gap, len, {w: 3.8, skin: 'deck', rail: 1, guard: 1, clr: 1, ...o}); },
  hide(len, h, o = {}) { return this.climb(len, h, {w: 5.4, skin: 'hide', ...o}); },
  // a fallen trunk to balance on
  trunk(gap, len, o = {}) {
    return this.roof(gap, len, {w: 1.25, skin: 'trunk', plain: 1, ...o});
  },
  // stepping stones over water, until so many metres of the way are left
  steps(most, left = 0) {
    for (let i = 0; i < most && this.left() > left; i++) { this.aim(4, .5); this.stone(i ? 1.15 : 1.5, {dx: [0, 1.5, 0, -1.5][i % 4]}); }
    return this;
  },
  // a basket on a rope, down to whatever is at its other end
  cable(len, clr = 1.1) { this.aim(len, .65); const [x, z] = this.at(0, -len - 2); return this.line(len, min(9, max(1.4, this.y - this.ground.base(x, z) - clr))); },
  // repeats a few steps until so many metres of the way are left
  until(left, steps) { for (let i = 0; i < 40 && this.left() > left; i++) steps[i % steps.length](this); return this; },
};
SKINS.trunk = (b, p, w, len, y) => {
  const B = b.bin(), {r} = b, m = new T.Matrix4().makeRotationY(p.yaw).multiply(new T.Matrix4().makeRotationX(PI / 2)).setPosition(p.x, y - .5, p.z);
  const g = new T.CylinderGeometry(.5, .6, len, 14, 6), P = g.attributes.position;
  for (let i = 0; i < P.count; i++) { const a = atan2(P.getZ(i), P.getX(i)), k = 1 + .07 * sin(a * 5 + P.getY(i) * .8) + .03 * sin(a * 11); if (hypot(P.getX(i), P.getZ(i)) > .1) { P.setX(i, P.getX(i) * k); P.setZ(i, P.getZ(i) * k); } }
  g.computeVertexNormals();
  B.geo(g, m, 0x8f8274, 'bark');
  for (const s of [-1, 1]) for (const e of [-1, 1]) { const [x, z] = b.at(s * .8, e * len * .36, p); B.scan('r4', x, y - .95, z, r() * 6, 1.5, FIELD[0], 0, 1.6); }
};

// ---------- the lakes and ponds of the map ----------
export class Lakes {
  constructor(waters, group, fog) {
    this.list = waters;
    this.water = new Water(waters[0].y);
    this.water.mat.uniforms.fc.value.copy(fog);
    this.g = new T.Group();
    for (const {p, y} of waters) {
      // the shore is the outline of the map, rounded; the ground is too coarse to cut the water neatly by itself
      const shore = new T.CatmullRomCurve3(p.map(([x, z]) => new T.Vector3(x, 0, z)), true, 'centripetal').getPoints(p.length * 5);
      const shape = new T.Shape(shore.map((q) => new T.Vector2(q.x, -q.z)));
      const m = new T.Mesh(new T.ShapeGeometry(shape).rotateX(-PI / 2), this.water.mat);
      m.position.y = y;
      this.g.add(m);
    }
    group.add(this.g);
  }
  inSight(cam) {
    const sight = new T.Frustum().setFromProjectionMatrix(new T.Matrix4().multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse));
    return this.g.children.some((m) => sight.intersectsObject(m));
  }
  // the mirror belongs to the closest water
  near(p) { let d = 1e9; for (const w of this.list) { const e = inside(w.p, p[0], p[2]) ? 0 : polyIn(w.p, p[0], p[2]); if (e < d) { d = e; this.water.y = w.y; } } return d; }
  render(p, R, scene, back, cam, dt) { if (this.near(p) < 90 && this.inSight(cam)) this.water.render(R, scene, back, cam, dt); }
  ripple(x, z, a) { this.water.ripple(x, z, a); }
}
let brook;
export function streams(lines, ground) {
  brook ||= live(new T.MeshStandardMaterial({color: 0x24403c, roughness: .08, metalness: .1, envMapIntensity: 1.3, side: T.DoubleSide}), 'plain');
  const pos = [], idx = [];
  for (const line of lines) {
    const l = line.length < 3 ? line : new T.CatmullRomCurve3(line.map(([x, z]) => new T.Vector3(x, 0, z)), false, 'centripetal').getPoints(line.length * 5).map((p) => [p.x, p.z]);
    let first = true;
    for (let i = 0; i < l.length - 1; i++) {
      const [a, b] = [l[i], l[i + 1]], d = hypot(b[0] - a[0], b[1] - a[1]) || 1, nx = -(b[1] - a[1]) / d, nz = (b[0] - a[0]) / d, n = max(1, round(d / 2.5));
      for (let j = 0; j < n; j++) {
        const x = a[0] + (b[0] - a[0]) * j / n, z = a[1] + (b[1] - a[1]) * j / n, w = 1 + .3 * sin(x * .31 + z * .17) + .16 * sin(x * .9 - z * .6), y = ground.at(x, z) + .07;
        pos.push(x + nx * w, y, z + nz * w, x - nx * w, y, z - nz * w);
        const k = pos.length / 3;
        if (!first) idx.push(k - 4, k - 2, k - 3, k - 3, k - 2, k - 1);
        first = false;
      }
    }
  }
  const g = new T.BufferGeometry();
  g.setAttribute('position', new T.Float32BufferAttribute(pos, 3));
  g.setIndex(idx);
  g.computeVertexNormals();
  const m = new T.Mesh(g, brook);
  m.receiveShadow = true;
  return m;
}

// ---------- grass, reeds and anemones: one small plant each, copied many times ----------
function blades(r, count, height, spread, thick, colours, heads = 0) {
  const pos = [], col = [], nor = [], c = new T.Color();
  const tri = (a, b, d, ca, cb) => { for (const [q, k] of [[a, ca], [b, ca], [d, cb]]) { pos.push(...q); col.push(...k); nor.push(q[0] * .4, 1, q[2] * .4); } };
  for (let i = 0; i < count; i++) {
    const a = r() * 6.28, d = r() * spread, x = cos(a) * d, z = sin(a) * d, h = height * (.55 + r() * .45), t = r() * 6.28, wx = cos(t) * thick, wz = sin(t) * thick, lean = h * (.12 + r() * .3), tx = x + cos(a) * lean, tz = z + sin(a) * lean;
    const tip = c.set(colours[floor(r() * colours.length)]).toArray(), root = tip.map((v) => v * .6), mid = tip.map((v) => v * .9), mx = x + (tx - x) * .4, mz = z + (tz - z) * .4;
    tri([x - wx, 0, z - wz], [x + wx, 0, z + wz], [mx + wx * .8, h * .6, mz + wz * .8], root, mid);
    tri([x - wx, 0, z - wz], [mx + wx * .8, h * .6, mz + wz * .8], [mx - wx * .8, h * .6, mz - wz * .8], root, mid);
    tri([mx - wx * .8, h * .6, mz - wz * .8], [mx + wx * .8, h * .6, mz + wz * .8], [tx, h, tz], mid, tip);
    if (i < heads) { const brown = [.11, .055, .025], R = thick * 2.2; for (let k = 0; k < 4; k++) { const e = k * PI / 2, f = e + PI / 2, A = [tx + cos(e) * R, h - .02, tz + sin(e) * R], B = [tx + cos(f) * R, h - .02, tz + sin(f) * R]; tri(A, B, [B[0], h + .24, B[2]], brown, brown); tri(A, [B[0], h + .24, B[2]], [A[0], h + .24, A[2]], brown, brown); } }
  }
  return plant(pos, nor, col);
}
function plant(pos, nor, col) {
  const g = new T.BufferGeometry();
  for (const [n, a] of [['position', pos], ['normal', nor], ['color', col]]) g.setAttribute(n, new T.Float32BufferAttribute(a, 3));
  g.keep = true;
  return g;
}
function anemone(r) {
  const pos = [], nor = [], col = [], c = new T.Color();
  for (let k = 0; k < 4; k++) {
    const x = (r() - .5) * .5, z = (r() - .5) * .5, h = .2 + r() * .14, red = c.set([0xc4161c, 0xd42a24, 0xb01226][floor(r() * 3)]).toArray(), put = (q, n, v) => { pos.push(...q); nor.push(...n); col.push(...v); };
    for (const q of [[x - .006, 0, z], [x + .006, 0, z], [x, h, z]]) put(q, [0, 1, 0], [.09, .16, .04]);
    for (let i = 0; i < 7; i++) { const a = i * PI * 2 / 7, b = a + .95; put([x, h, z], [0, 1, 0], [.03, .01, .04]); put([x + cos(a) * .06, h + .025, z + sin(a) * .06], [cos(a) * .5, 1, sin(a) * .5], red); put([x + cos(b) * .06, h + .025, z + sin(b) * .06], [cos(b) * .5, 1, sin(b) * .5], red); }
  }
  return plant(pos, nor, col);
}
const PATCH = 26;
let kinds;
// patches of plants, each kind drawn in one go. Far away fewer of them are drawn, so the field looks as full
class Meadow {
  constructor(patches) { this.patches = patches; this.meshes = Object.values(patches).map((k) => k.mesh); this.sight = new Sight; this.age = 0; }
  see(cam, share = 1) {
    if (this.age++ % 6 && !this.sight.old(cam)) return;
    this.age = 1;
    this.sight.look(cam);
    const {x, z} = cam.position;
    for (const {mesh, list} of Object.values(this.patches)) {
      let n = 0;
      for (const {at, center: c, r} of list) {
        if (!this.sight.has(c.x, c.y, c.z, r + (mesh.castShadow ? 6 : 0))) continue;
        const m = Math.ceil(at.length / 16 * share * min(1, max(.3, 1.25 - max(0, hypot(c.x - x, c.z - z) - r) / 48)));
        mesh.instanceMatrix.array.set(at.subarray(0, m * 16), n * 16);
        n += m;
      }
      mesh.count = n;
      mesh.visible = n > 0;
      upload(mesh.instanceMatrix, n);
    }
  }
}
export function meadow(b, D, way) {
  const r = rng(91), {ground, waters} = b;
  if (!kinds) {
    const material = live(new T.MeshStandardMaterial({vertexColors: true, side: T.DoubleSide, roughness: .8, envMapIntensity: .6}), 'leaf');
    kinds = {
      grass: [blades(r, 13, .42, .4, .023, [0x93c04c, 0x7cad42, 0xa9c65c, 0xc6c574]), material],
      reeds: [blades(r, 15, 2.1, .42, .02, [0x8ea053, 0xa7ab62, 0x74903f, 0xb9ae72], 4), material],
      anemone: [anemone(r), material],
    };
  }
  const cells = {}, put = (kind, x, y, z, s) => { const k = [kind, floor(x / PATCH), floor(z / PATCH)].join(); (cells[k] ||= []).push([x, y, z, s]); };
  const walked = (x, z) => b.plats.some((q) => abs(x - q.x) < 9 && abs(z - q.z) < 9 && abs((x - q.x) * q.c - (z - q.z) * q.s) < q.hx + .1 && abs((x - q.x) * q.s + (z - q.z) * q.c) < q.hz + .1);
  const trodden = (x, z) => D.lines.some((l) => l.some((q, i) => i && near(x, z, l[i - 1], q) < 1.3));
  for (const [x, y, z, s] of b.tufts) put('grass', x, y, z, s);
  for (let i = 0; i < 15000; i++) {
    const q = way[floor(r() * way.length)], a = r() * 6.28, d = 2.4 + r() * r() * 24, x = q[0] + cos(a) * d, z = q[1] + sin(a) * d;
    if (D.within && !inside(D.within, x, z) || ground.water(x, z) !== null || walked(x, z) || trodden(x, z)) continue;
    put(r() < (D.mown ? .008 : .045) ? 'anemone' : 'grass', x, ground.at(x, z) - .04, z, D.mown ? .4 + r() * .4 : .8 + r() * .9);
  }
  for (const {p, y} of waters) p.forEach((a, i) => {
    const c = p[(i + 1) % p.length], l = hypot(c[0] - a[0], c[1] - a[1]);
    for (let t = 0; t < l; t += .5 + r() * 1.6) {
      if (sin((a[0] + a[1] + t) * .11) < -.25) continue; // open shore between the reeds
      const x = a[0] + (c[0] - a[0]) * t / l + (r() - .5) * 3.4, z = a[1] + (c[1] - a[1]) * t / l + (r() - .5) * 3.4;
      if (!way.some((q) => hypot(q[0] - x, q[1] - z) < 3.2)) put('reeds', x, min(y, ground.at(x, z)) - .1, z, .7 + r() * .55);
    }
  });
  const m = new T.Matrix4(), out = {};
  for (const k in cells) {
    // in no order, so that a part of the patch is spread over all of it
    const [kind] = k.split(','), list = cells[k].map((q) => [r(), q]).sort((a, b) => a[0] - b[0]).map((q) => q[1]), at = new Float32Array(list.length * 16), box = new T.Box3;
    list.forEach(([x, y, z, s], i) => { m.makeRotationY(x * 9 + z * 5).scale(new T.Vector3(s, s, s)).setPosition(x, y, z).toArray(at, i * 16); box.expandByPoint(new T.Vector3(x, y, z)); });
    const ball = box.getBoundingSphere(new T.Sphere);
    (out[kind] ||= {list: [], n: 0}).list.push({at, center: ball.center, r: ball.radius + (kind === 'reeds' ? 2.5 : 1)});
    out[kind].n += list.length;
  }
  for (const kind in out) {
    const I = out[kind].mesh = new T.InstancedMesh(...kinds[kind], out[kind].n);
    I.instanceMatrix.setUsage(T.DynamicDrawUsage);
    Object.assign(I, {receiveShadow: true, castShadow: kind === 'reeds', frustumCulled: false});
  }
  return new Meadow(out);
}
export const near = (x, z, a, b) => { const X = b[0] - a[0], Z = b[1] - a[1], t = min(1, max(0, ((x - a[0]) * X + (z - a[1]) * Z) / (X * X + Z * Z || 1))); return hypot(x - a[0] - X * t, z - a[1] - Z * t); };
