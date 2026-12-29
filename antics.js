// The nonsense of a cat: it scratches a rug, pushes a pot off its stand, naps in the sun, and meows. Only when the player asks:
// one button, which meows, or does what the thing beside the cat is good for.
import * as T from './three.js';
import {Bins, clamp, rng} from './world.js';
import {turnTo} from './sim.js';

const {sin, cos, PI, hypot, atan2, min, max, abs} = Math;
const REACH = 5, APART = 48, STEP = 3; // from how far it is offered; metres of way between two things; seconds to get there
const Q = new T.Matrix4, box = (b, w, h, d, x, y, z, color, kind) => b.geo(new T.BoxGeometry(w, h, d), Q.makeTranslation(x, y, z), color, kind);
const tube = (b, r0, r1, h, x, y, z, color, kind, n = 14) => b.geo(new T.CylinderGeometry(r0, r1, h, n), Q.makeTranslation(x, y, z), color, kind);

// every thing stands around its own zero and is used from its +z side, `far` metres away
const THINGS = {
  rug: {far: .74, long: 2.1, build(b, r) {
    for (const s of [-1, 1]) { tube(b, .035, .045, 1.5, s * .78, .75, 0, 0x7a5434, 'wood'); box(b, .07, .05, .62, s * .78, .03, 0, 0x7a5434, 'wood'); }
    b.geo(new T.CylinderGeometry(.03, .03, 1.7, 10), new T.Matrix4().makeRotationZ(PI / 2).setPosition(0, 1.46, 0), 0x8a6038, 'wood');
    const [ground, band, line] = [[0x9d2f2c, 0x23364f, 0xe6c98a], [0x27507a, 0xa33a30, 0xeadcb8], [0x7a2338, 0xc98a3a, 0xf0e2c0]][Math.floor(r() * 3)];
    for (const z of [-.035, .035]) {
      const tall = z > 0 ? 1.28 : .9, H = tall / 9;
      for (let i = 0; i < 9; i++) box(b, 1.3, H + .002, .018, 0, 1.47 - H * (i + .5), z, i === 0 || i === 8 ? line : i % 4 === 1 ? band : ground, 'linen');
      for (let i = -3; i <= 3; i++) for (const k of [2.5, 4.5, 6.5]) box(b, .1, .1, .024, i * .18, 1.47 - H * k, z, (i + k) % 2 > 1 ? band : line, 'linen');
      for (let i = -9; i <= 9; i++) box(b, .012, .07, .01, i * .068, 1.44 - tall, z, line, 'linen');
    }
  }},
  // in the open country: the trunk of an old tree
  trunk: {far: .7, long: 2.1, build(b) {
    tube(b, .2, .29, 1.7, 0, .85, 0, 0x7d6248, 'bark', 11); tube(b, .19, .2, .05, 0, 1.72, 0, 0xc9a878, 'wood', 11);
    b.geo(new T.CylinderGeometry(.05, .08, .5, 8), new T.Matrix4().makeRotationZ(-.9).setPosition(.3, 1.35, 0), 0x7d6248, 'bark');
  }},
  pot: {far: .62, long: 1.9, build(b) { box(b, .52, .34, .46, 0, .17, 0, 0xe2cfa6, 'ashlar'); }},
  nap: {far: .36, long: 9, build(b, r) {
    const color = [0xc8553d, 0x3f6f8f, 0xd9a441][Math.floor(r() * 3)];
    b.geo(new T.SphereGeometry(1, 22, 12), new T.Matrix4().makeScale(.86, .1, .8).setPosition(0, .1, 0), color, 'linen');
    b.geo(new T.TorusGeometry(.84, .024, 8, 44), new T.Matrix4().makeRotationX(PI / 2).scale(new T.Vector3(1, .93, 1)).setPosition(0, .1, 0), 0xf2e3c2, 'linen');
  }},
};
const potBins = () => {
  const b = new Bins, clay = 0xb5623c;
  tube(b, .17, .115, .26, 0, .13, 0, clay, 'plain', 18); tube(b, .19, .19, .05, 0, .27, 0, 0xc06a42, 'plain', 18); tube(b, .155, .155, .02, 0, .27, 0, 0x4a3425, 'plain', 14);
  for (let i = 0; i < 16; i++) { const a = i * 2.4, k = .35 + (i % 5) * .13; b.geo(new T.SphereGeometry(1, 6, 4), new T.Matrix4().makeRotationY(-a).multiply(new T.Matrix4().makeRotationZ(1.25 - k * .7)).scale(new T.Vector3(.13, .012, .045)).setPosition(cos(a) * .1, .34 + k * .17, sin(a) * .1), i % 4 ? 0x5f8f43 : 0x7fae55, 'plain'); }
  for (let i = 0; i < 4; i++) b.geo(new T.SphereGeometry(.035, 8, 6), new T.Matrix4().makeTranslation(cos(i * 1.7) * .1, .5 - i * .02, sin(i * 1.7) * .1), 0xd8364a, 'plain');
  return b;
};

export class Antics {
  constructor(L, group, seed) {
    const r = rng(seed);
    this.spots = []; this.now = null; this.call = 0; this.shards = [];
    const order = L.L.skin ? ['pot', 'trunk', 'nap'] : ['pot', 'rug', 'nap'];
    for (const o of L.spots || []) Object.assign(this.put(o.kind, o, group, r), {boxes: [], rounds: []});
    if (L.spots) return;
    let last = L.S[0] - APART + 34;
    for (const [i, q] of L.route.entries()) {
      const p = L.plats.find((o) => o.kind === 'roof' && !o.side && !o.hall && o.hx >= 2.9 && o.hz >= 3 && abs(o.y - q[1]) < .1 && hypot(o.x - q[0], o.z - q[2]) < 3);
      if (!p || p.used || L.S[i] - last < APART || p === L.goal || L.S[i] > L.S.at(-1) - 20) continue;
      for (let k = 0; k < 14; k++) {
        const s = r() < .5 ? -1 : 1, lx = s * (p.hx - .62), lz = (r() - .5) * (p.hz * 2 - 3), x = p.x + lx * p.c + lz * p.s, z = p.z - lx * p.s + lz * p.c;
        const free = (list, more) => list.every((o) => o.x == null || abs((o.y ?? p.y) - p.y) > 3 || hypot(o.x - x, o.z - z) > more + (o.r || (o.hx ? max(o.hx, o.hz) : .4)));
        if (!free(L.items, .7) || !free(L.fx.filter((o) => o.t === 'solid' || o.t === 'jar' || o.t === 'line' || o.t === 'awn'), .8) || !free(L.plats.filter((o) => o !== p && o.hx < 2.5), .9) || L.lines.some((l) => [l.a, l.b].some((e) => hypot(e[0] - x, e[2] - z) < 3))) continue;
        const kind = order[this.spots.length % 3], yaw = p.yaw - s * PI / 2; // its front looks to the middle of the roof
        const o = this.put(kind, {x, y: p.y, z, yaw}, group, r), close = (q) => hypot(q.x - x, q.z - z) < 8;
        // what stands around it and could be in the way
        o.boxes = L.plats.filter((q) => q !== p && q.hx < 3 && close(q) && q.y > p.y + .15 && q.y < p.y + 4);
        o.rounds = L.fx.filter((q) => (q.t === 'solid' || q.t === 'jar') && close(q) && abs(q.y - p.y) < 1);
        p.used = true; last = L.S[i];
        break;
      }
    }
  }
  put(kind, {x, y, z, yaw, size = 1}, group, r) {
    const {build, far} = THINGS[kind], b = new Bins;
    build(b, r);
    const m = b.mesh(), o = {kind, x, y, z, yaw, m, size, at: [x + sin(yaw) * far * size, z + cos(yaw) * far * size], face: yaw};
    if (kind === 'pot') { o.pot = potBins().mesh(); o.pot.position.y = .34; m.add(o.pot); }
    m.position.set(x, y, z);
    m.rotation.y = yaw;
    m.scale.setScalar(size);
    group.add(m);
    this.spots.push(o);
    return o;
  }
  // the thing the button would use just now
  near(sim) {
    const p = sim.p;
    if (sim.st !== 'ground' || sim.car) return null;
    return this.spots.find((o) => !(o.kind === 'pot' && o.done) && abs(o.y - p[1]) < .4 && hypot(o.at[0] - p[0], o.at[1] - p[2]) < REACH * Math.sqrt(o.size) && this.open(o, p)) || null;
  }
  // is the straight way to it free?
  open(o, p) {
    const dx = o.at[0] - p[0], dz = o.at[1] - p[2], n = Math.ceil(hypot(dx, dz) / .3);
    for (let i = 0; i <= n; i++) {
      const x = p[0] + dx * i / n, z = p[2] + dz * i / n;
      if (o.rounds.some((q) => hypot(q.x - x, q.z - z) < q.r + .3)) return false;
      if (o.boxes.some((q) => { const a = x - q.x, b = z - q.z; return abs(a * q.c - b * q.s) < q.hx + .32 && abs(a * q.s + b * q.c) < q.hz + .32; })) return false;
    }
    return true;
  }
  // the button. Answers what the cat begins
  press(sim) {
    if (this.now) return null;
    const spot = this.near(sim);
    if (spot) { this.now = {spot, t: 0, walk: 0}; return spot.kind; }
    this.call = .75;
    return 'meow';
  }
  stop() { this.now = null; }
  // while the cat is busy: where it should go (`inp`) and how its body stands (`pose`). `tell` hears what happens
  step(dt, sim, tell) {
    this.call = max(0, this.call - dt);
    this.fall(dt, tell);
    for (const o of this.spots) o.m.visible = hypot(o.x - sim.p[0], o.z - sim.p[2]) < 75;
    const n = this.now;
    if (!n) return null;
    const {spot: o} = n, p = sim.p, dx = o.at[0] - p[0], dz = o.at[1] - p[2], d = hypot(dx, dz), still = {x: 0, z: 0};
    if (sim.st !== 'ground' || abs(o.y - p[1]) > .5) { this.stop(); return null; }
    if (!n.there) {
      if ((n.walk += dt) > STEP || sim.blocked && n.walk > .6) { this.stop(); return null; }
      if (d > .16 * o.size) { const k = clamp(d / 1.3 / o.size, .22, .75); return {inp: {x: dx / d * k, z: dz / d * k, auto: true}, pose: null}; }
      n.there = true;
    }
    sim.face = turnTo(sim.face, o.face, 7 * dt);
    p[0] += dx * min(1, dt * 8); p[2] += dz * min(1, dt * 8);
    if (abs((o.face - sim.face + PI * 5) % (2 * PI) - PI) > .3) return {inp: still, pose: {}};
    const was = n.t, t = n.t += dt, beat = (every, from = 0) => Math.floor((t - from) / every) > Math.floor((was - from) / every);
    const pose = {};
    if (o.kind === 'rug' || o.kind === 'trunk') { pose.scratch = t < THINGS.rug.long - .3; if (pose.scratch && t > .35 && beat(.24)) tell('scratch', o); }
    if (o.kind === 'pot') { pose.paw = t < 1.6 ? max(0, sin(t * 9.5)) : 0; if (!o.done && beat(.66, .17)) { o.slide = (o.slide || 0) + .13; tell('push', o); if (o.slide > .3) this.topple(o); } }
    if (o.kind === 'nap') { pose.nap = true; if (beat(1.7)) tell('purr', o); }
    if (t > THINGS[o.kind].long) { if (!o.prize) { o.prize = true; tell('prize', o); } if (o.kind !== 'nap') this.stop(); }
    return {inp: still, pose};
  }
  topple(o) { o.done = true; o.drop = {t: 0}; }
  fall(dt, tell) {
    for (const o of this.spots) {
      if (o.slide && !o.drop) o.pot.position.z += (-o.slide - o.pot.position.z) * min(1, dt * 16);
      if (!o.drop || o.broken) continue;
      const t = o.drop.t += dt, q = o.pot.position;
      q.z = -.26 - t * .5; q.y = .34 - 4.9 / o.size * t * t; o.pot.rotation.x = -t * 5.5;
      if (q.y < -.05) { o.broken = true; o.pot.visible = false; tell('crash', o); }
    }
  }
}
