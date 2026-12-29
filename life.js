// Who lives where: places the same kinds of Npc in every neighbourhood, by its own map.
import {CITY, inside, polyIn} from './city.js';
import {rng, lerp} from './world.js';
import {Floor, at, shape} from './npc.js';
import {Birds, Pigeon, Swift, Duck, StreetCat, Kitten} from './animals.js';
import {Herd, Gazelle} from './gazelles.js';
import {Pack, Dog} from './dogs.js';
import {Beast, beastStage} from './beasts.js';
import {near} from './nature.js';
import {Crowd, Vendor, Neighbour, Passer} from './people.js';

const {sin, cos, PI, abs, hypot, min, max, floor, round} = Math;
// ---------- pigeons, in flocks on the roofs of the way ----------
const PIGEONS = [0x9a9aa4, 0x7c808c, 0xb8b0a8, 0xd8d2c8].map((coat) => ({coat}));
const CROWS = [{coat: 0x8f8d88, neck: 0x17181a, size: 2.1}];                              // the hooded crow
const PARAKEET = {coat: 0x6fb83c, neck: 0xb5463c, shape: [1.5, 1.4, 2.5], low: .62};      // green, long tailed, loud

function pigeons(level, r, flocks = 4, size = 5, kinds = PIGEONS) {
  const roofs = level.plats.filter((q, i) => q.kind === 'roof' && i > 3 && !q.side && q !== level.goal), out = [];
  for (let k = 0; k < flocks; k++) {
    const q = roofs[floor((k + .4 + r() * .4) / flocks * roofs.length)], side = r() < .5 ? 1 : -1, flock = {alarm: 0};
    for (let j = 0; q && j < size; j++) out.push(new Pigeon({...at(q, side * (.55 + r() * .35) * q.hx, (r() - .5) * q.hz * 1.1), y: q.y + .13, yaw: r() * 6}, kinds[floor(r() * kinds.length)], flock));
  }
  return out;
}

// ---------- cats live on the real roofs beside the way; where there are none, on a wide roof of the way itself ----------
function streetCats(level, r, count = 6) {
  return Array.from({length: count}, (_, k) => {
    const from = (k + .3) / count, to = (k + 1.1) / count, spot = realRoof(level, r, from, to) || wideRoof(level, r, from, to);
    return spot && new StreetCat({...spot.place, yaw: r() * 6}, spot.floor, 1 + k % 4, r);
  }).filter(Boolean);
}
// what stands on a roof near a point: other roofs, crates, boilers
function clutter(level, y, x, z, own) {
  const close = (o) => o !== own && abs(o.y - y) < 2.4 && hypot(o.x - x, o.z - z) < 60;
  return [
    ...level.plats.filter((q) => close(q)).map((q) => shape.box(q, .45)),
    ...level.fx.filter((f) => f.t === 'solid' && close(f)).map((f) => shape.round(f.x, f.z, f.r + .4)),
  ];
}
function around(level, r, from, to, near, wide) {
  const {route} = level, q = route[min(route.length - 1, floor(lerp(from, to, r()) * route.length))], a = r() * 2 * PI, d = near + r() * wide;
  return {q, x: q[0] + sin(a) * d, z: q[2] + cos(a) * d};
}
function realRoof(level, r, from, to) {
  for (let tries = 0; tries < 60; tries++) {
    const {q, x, z} = around(level, r, from, to, 3.5, 6);
    const roof = level.realRoofs.find((o) => o.y < q[1] + 1.2 && o.y > q[1] - 5 && hypot(o.cx - x, o.cz - z) < o.r && inside(o.p, x, z));
    if (!roof) continue;
    const floor = new Floor(() => roof.y, shape.outline(roof.p, -.7), clutter(level, roof.y, x, z));
    if (floor.holds(x, z)) return {place: {x, z}, floor};
  }
  return null;
}
function wideRoof(level, r, from, to) {
  const wide = level.plats.filter((q) => q.kind === 'roof' && q.hx > 1.8 && q !== level.goal), q = wide[floor(lerp(from, min(1, to), r()) * (wide.length - 1))];
  if (!q) return null;
  const place = at(q, (r() < .5 ? 1 : -1) * (q.hx - .9), (r() - .5) * q.hz), top = new Floor(() => q.y, shape.box(q, -.7), clutter(level, q.y, q.x, q.z, q));
  return top.holds(place.x, place.z) ? {place, floor: top} : null;
}

// ---------- people: sellers and shoppers in the lanes of the market, neighbours on balconies, visitors on the walls, passers-by in the streets.
// Nobody but animals walks on the roofs ----------
function market(level, crowd, r) {
  return level.fx.filter((f) => f.t === 'hall').flatMap((f) => {
    const lane = {x: f.x, z: f.z, c: cos(f.yaw), s: sin(f.yaw)}, height = () => f.floor, out = [];
    const walk = new Floor(height, shape.box(lane, 0, f.half - .75, f.len / 2 - .6)), stalls = round(f.len / 5);
    for (let k = 0; k < stalls; k++) {
      const side = k % 2 ? 1 : -1, z = (k + .5 - stalls / 2) * f.len / stalls;
      out.push(new Vendor(crowd, {...at(lane, side * (f.half - .3), z), yaw: f.yaw + side * PI / 2}, new Floor(height, () => true), r));
      if (k % 3 < 2) out.push(new Passer(crowd, {...at(lane, (r() - .5) * f.half, z + 1.2), yaw: r() * 6}, walk, r));
    }
    return out;
  });
}
// neighbours on the balconies that look at the way
function neighbours(level, crowd, r) {
  return level.balconies.map((q) => {
    const top = new Floor(() => q.y, (x, z) => { const X = x - q.x, Z = z - q.z; return abs(X * q.c - Z * q.s) < q.w / 2 - .35 && abs(X * q.s + Z * q.c + q.depth / 2) < q.depth / 2 - .3; });
    const along = (k) => { const p = at(q, k * q.w, -q.depth + .42); return [p.x, p.z]; };
    const [x, z] = along((r() - .5) * .5);
    return new Neighbour(crowd, {x, z, yaw: q.yaw, along}, top, r);
  });
}
// visitors on the walls promenade, along one side of it
function promenade(level, crowd, r) {
  return level.plats.filter((q) => q.kind === 'roof' && q.guard === 1 && q.hz > 6).filter((q, i) => i % 2).map((q) => {
    const side = r() < .5 ? 1 : -1, strip = {...q, ...at(q, side * (q.hx - .5), 0)};
    const walk = new Floor(() => q.y, shape.box(strip, 0, .35, q.hz - 1), clutter(level, q.y, q.x, q.z, q));
    const spot = [0, .5, -.5].map((k) => at(strip, 0, k * q.hz)).find((p) => walk.holds(p.x, p.z));
    return spot && new Passer(crowd, {...spot, yaw: q.yaw}, walk, r);
  }).filter(Boolean);
}
// whoever walks on the ground between the houses; `put` makes it for its place
function street(level, put, r, count = 26) {
  const rides = [...new Set((level.trains || []).map((t) => t.track))];
  const {b: houses, cars} = CITY.lv[level.lv], out = [], height = (x, z) => level.ground.at(x, z);
  for (let tries = 0; tries < 900 && out.length < count; tries++) {
    const k = out.length / count, {q, x, z} = around(level, r, k, k + 1 / count, 4, 11);
    if (!level.streets && height(x, z) > q[1] - 1.5) continue;
    const near = houses.filter(({p}) => p.some(([a, b]) => hypot(a - x, b - z) < 45)).map(({p}) => shape.outline(p, .45));
    const parked = [];
    for (let i = 0; i < cars.length; i += 3) if (hypot(cars[i] / 10 - x, cars[i + 1] / 10 - z) < 30) parked.push(shape.round(cars[i] / 10, cars[i + 1] / 10, 2.3));
    const loose = (level.boxes || []).filter((o) => hypot(o.cx - x, o.cz - z) < 40).map((o) => shape.outline(o.p, .4));
    const built = level.plats.filter((o) => hypot(o.x - x, o.z - z) < 40).map((o) => shape.box(o, o.kind === 'hall' || o.hall ? 5 : .5));
    const rails = (x, z) => rides.some((t) => { const p = t.at(t.near(x, z)); return hypot(p.x - x, p.z - z) < 2.3; });
    const seats = level.tables.filter(([a, b]) => hypot(a - x, b - z) < 30).map(([a, b]) => shape.round(a, b, 1.3));
    const floor = new Floor(height, shape.round(x, z, 26), [...near, ...parked, ...built, ...loose, ...seats, rails]);
    if (floor.holds(x, z)) out.push(put({x, z, yaw: r() * 6}, floor, out.length));
  }
  return out;
}

// ---------- the open country: visitors on the paths, gazelles on the meadows, ducks on the water ----------
const open = (level, grow = .6) => (x, z) => level.ground.water(x, z) === null && !level.plats.some((q) => hypot(q.x - x, q.z - z) < q.hx + q.hz + 2 && shape.box(q, grow)(x, z));
// asked about the same ground again and again: every half metre is worked out once
const once = (f) => { const known = new Map(); return (x, z) => { const k = Math.round(x * 2) * 65536 + Math.round(z * 2); let v = known.get(k); if (v === undefined) known.set(k, v = f(x, z)); return v; }; };
function visitors(level, crowd, r, count = 16) {
  const {paths} = CITY.lv[level.lv], height = (x, z) => level.ground.at(x, z), free = open(level), out = [];
  for (let tries = 0; tries < 600 && out.length < count; tries++) {
    const l = paths[floor(r() * paths.length)], i = floor(r() * (l.length - 1)), t = r(), x = lerp(l[i][0], l[i + 1][0], t), z = lerp(l[i][1], l[i + 1][1], t);
    if (!level.route.some((q) => hypot(q[0] - x, q[2] - z) < 30)) continue;
    const floor_ = new Floor(height, (a, b) => free(a, b) && paths.some((p) => p.some((q, k) => k && near(a, b, p[k - 1], q) < 1.4)));
    if (floor_.holds(x, z)) out.push(new Passer(crowd, {x, z, yaw: r() * 6}, floor_, r));
  }
  return out;
}
function gazelles(level, stage, r, herds) {
  const free = open(level, 1.2), {b: houses} = CITY.lv[level.lv], out = [];
  const clear = (x, z) => free(x, z) && !houses.some(({p}) => hypot(p[0][0] - x, p[0][1] - z) < 40 && polyIn(p, x, z) < 3);
  const floor_ = new Floor((x, z) => level.ground.at(x, z), once(clear));
  const run = (a, b) => { const d = hypot(b[0] - a[0], b[1] - a[1]); for (let t = 0; t <= d; t += 1.5) if (![-4, 0, 4].every((o) => clear(lerp(a[0], b[0], t / d) + o, lerp(a[1], b[1], t / d) + o))) return false; return true; };
  const spots = Array.from({length: 500}, () => { const q = around(level, r, 0, 1, 7, 13); return [q.x, q.z, q.q]; }).filter(([x, z]) => clear(x, z));
  for (let h = 0; h < herds; h++) {
    // each herd has two or three meadows with a clear run between them
    const from = level.route[floor((h + .5) / herds * level.route.length)], first = spots.filter(([x, z]) => hypot(x - from[0], z - from[2]) < 75);
    let best = [];
    for (const a of first.slice(0, 25)) {
      const b = spots.find((s) => { const d = hypot(s[0] - a[0], s[1] - a[1]); return d > 26 && d < 60 && run(a, s); });
      if (b) { const c = spots.find((s) => { const d = hypot(s[0] - b[0], s[1] - b[1]); return d > 26 && d < 60 && hypot(s[0] - a[0], s[1] - a[1]) > 20 && run(b, s) && run(s, a); }); best = c ? [a, b, c] : best.length ? best : [a, b]; if (c) break; }
    }
    if (!best.length) continue;
    const herd = {meadows: best, at: 0, alarm: 0};
    for (let k = 0, n = 6 + floor(r() * 3); k < n; k++) { const a = k * 2.4, d = 2 * Math.sqrt(k); if (clear(best[0][0] + cos(a) * d, best[0][1] + sin(a) * d)) out.push(new Gazelle(stage, herd, floor_, [cos(a) * d, sin(a) * d], r)); }
  }
  return out;
}
// dogs on the grass beside the way
function dogs(level, pack, r, count) {
  const free = open(level), height = (x, z) => level.ground.at(x, z), out = [];
  for (let tries = 0; tries < 400 && out.length < count; tries++) {
    const k = out.length / count, {x, z} = around(level, r, k, k + 1 / count, 5, 7), yard = shape.round(x, z, 17);
    const grass = new Floor(height, (a, b) => yard(a, b) && free(a, b));
    if (grass.holds(x, z)) out.push(new Dog(pack, {x, z, yaw: r() * 6}, grass, r));
  }
  return out;
}
// the animals of the zoo, each kind in its own yard; flamingos and elephants also wade along the edge of their water
function yards(level, r) {
  const height = (x, z) => level.ground.at(x, z), stages = {}, out = [], pools = level.waters.map((w) => w.p);
  for (const yard of CITY.lv[level.lv].yards || []) {
    const {kind, x: x0, z: z0} = yard, wades = kind === 'flamingo', round_ = shape.round(x0, z0, yard.r - (wades ? 0 : 1.6));
    const shallow = (x, z) => { const p = pools.find((p) => inside(p, x, z)); return p ? polyIn(p, x, z) < (wades ? 2.6 : 2) : !wades || pools.some((p) => polyIn(p, x, z) < 1.5); };
    const floor_ = new Floor(height, (x, z) => round_(x, z) && shallow(x, z) && !level.plats.some((q) => hypot(q.x - x, q.z - z) < q.hx + q.hz + 3 && shape.box(q, 2)(x, z)));
    const stage = stages[kind] ||= kind === 'gazelle' ? new Herd() : beastStage(kind);
    const spot = () => { for (let i = 0; i < 80; i++) { const a = r() * 2 * PI, d = Math.sqrt(r()) * yard.r, x = x0 + sin(a) * d, z = z0 + cos(a) * d; if (floor_.holds(x, z)) return {x, z, yaw: r() * 6}; } return null; };
    if (kind === 'gazelle') {
      const herd = {meadows: [[x0 - yard.r * .4, z0], [x0 + yard.r * .4, z0]], at: 0, alarm: 0};
      for (let k = 0; k < yard.n; k++) out.push(new Gazelle(stage, herd, floor_, [cos(k * 2.4) * 1.6 * Math.sqrt(k), sin(k * 2.4) * 1.6 * Math.sqrt(k)], r));
    } else for (let k = 0; k < yard.n; k++) { const place = spot(); if (place) out.push(new Beast(kind, stage, place, floor_, yard, r)); }
  }
  return {stages: Object.values(stages), all: out};
}
function ducks(level, r, count) {
  const ponds = level.waters.map((w) => {
    const free = open(level, .3), holds = (x, z) => inside(w.p, x, z) && polyIn(w.p, x, z) > 1.2 && !level.plats.some((q) => hypot(q.x - x, q.z - z) < 14 && shape.box(q, .5)(x, z));
    const spot = (near, d = 30) => { for (let i = 0; i < 60; i++) { const q = near || level.way[floor(r() * level.way.length)], a = r() * 6.28, x = (q.x ?? q[0]) + sin(a) * d * r(), z = (q.z ?? q[1]) + cos(a) * d * r(); if (holds(x, z)) return [x, z]; } return near ? [near.x, near.z] : null; };
    return {y: w.y, holds, spot};
  }).filter((w) => w.spot());
  return Array.from({length: ponds.length ? count : 0}, (_, k) => { const w = ponds[k % ponds.length]; return w.spot() && new Duck({...w, spot: (n, d) => w.spot(n, d) || w.spot() || [0, 0]}, r); }).filter(Boolean);
}

// ---------- everyone in one neighbourhood ----------
export class Population {
  constructor(level, scene, seed) {
    const r = rng(seed), wild = level.L.skin;
    this.scene = scene;
    this.small = level.L.small || 1;
    this.all = [];
    this.stages = [new Crowd()];
    const [people] = this.stages;
    this.add(...pigeons(level, r, wild ? 2 : 4), ...Array.from({length: 7}, () => new Swift(r)), ...(level.streets ? street(level, (place, floor, i) => new StreetCat(place, floor, 1 + i % 4, r), r, 6) : streetCats(level, r, wild ? 3 : 6)));
    if (wild) {
      const {people: most, herds, dogs: count, crows = 0, parakeets = 0} = level.L;
      this.all.push(...visitors(level, people, r, most));
      if (herds) { const herd = new Herd(); this.stages.push(herd); this.all.push(...gazelles(level, herd, r, herds)); }
      if (count) { const pack = new Pack(); this.stages.push(pack); this.all.push(...dogs(level, pack, r, count)); }
      this.add(...pigeons(level, r, crows, 3, CROWS), ...Array.from({length: parakeets}, () => new Swift(r, PARAKEET)));
      if (level.L.beasts) { const {stages, all} = yards(level, r); this.stages.push(...stages); this.all.push(...all); }
      this.add(...ducks(level, r, level.L.ducks));
    } else this.all.push(...market(level, people, r), ...neighbours(level, people, r), ...promenade(level, people, r), ...street(level, (place, floor) => new Passer(people, place, floor, r), r, level.L.people));
    this.stages.push(new Birds(this.all.filter((n) => n.body.colors)));
    scene.add(...this.stages.flatMap((s) => s.meshes));
    this.flocks = new Set(this.all.map((n) => n.flock || n.herd).filter(Boolean));
  }
  // where the hero is as small as life, the other cats are too
  add(...npcs) { for (const n of npcs) { if (n.kin) n.body.g.scale.setScalar(this.small); this.all.push(n); if (!n.body.colors) this.scene.add(n.body.g); } return npcs[0]; }
  kitten(place, coat) { return this.add(new Kitten(place, coat)); }
  update(world, dt, t) {
    for (const f of this.flocks) f.alarm -= dt;
    for (const n of this.all) n.update(world, dt, t);
    for (const s of this.stages) s.draw(world.sight, world.eye);
  }
}
