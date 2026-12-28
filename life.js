// Who lives where: places the same kinds of Npc in every neighbourhood, by its own map.
import {CITY, inside} from './city.js';
import {rng, lerp} from './world.js';
import {Floor, at, shape} from './npc.js';
import {Pigeon, Swift, StreetCat, Kitten} from './animals.js';
import {Crowd, Vendor, Neighbour, Passer} from './people.js';

const {sin, cos, PI, abs, hypot, min, max, floor, round} = Math;
// ---------- pigeons, in flocks on the roofs of the way ----------
const PIGEONS = [0x9a9aa4, 0x7c808c, 0xb8b0a8, 0xd8d2c8];

function pigeons(level, r, flocks = 4, size = 5) {
  const roofs = level.plats.filter((q, i) => q.kind === 'roof' && i > 3 && !q.side && q !== level.goal), out = [];
  for (let k = 0; k < flocks; k++) {
    const q = roofs[floor((k + .4 + r() * .4) / flocks * roofs.length)], side = r() < .5 ? 1 : -1, flock = {alarm: 0};
    for (let j = 0; q && j < size; j++) out.push(new Pigeon({...at(q, side * (.55 + r() * .35) * q.hx, (r() - .5) * q.hz * 1.1), y: q.y + .13, yaw: r() * 6}, PIGEONS[floor(r() * 4)], flock));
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
  const wide = level.plats.filter((q) => q.kind === 'roof' && q.hx > 1.8 && !q.climb && q !== level.goal), q = wide[floor(lerp(from, min(1, to), r()) * (wide.length - 1))];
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
function street(level, crowd, r, count = 26) {
  const {b: houses, cars} = CITY.lv[level.lv], out = [], height = (x, z) => level.ground.at(x, z);
  for (let tries = 0; tries < 900 && out.length < count; tries++) {
    const k = out.length / count, {q, x, z} = around(level, r, k, k + 1 / count, 4, 11);
    if (height(x, z) > q[1] - 1.5) continue;
    const near = houses.filter(({p}) => p.some(([a, b]) => hypot(a - x, b - z) < 45)).map(({p}) => shape.outline(p, .45));
    const parked = [];
    for (let i = 0; i < cars.length; i += 3) if (hypot(cars[i] / 10 - x, cars[i + 1] / 10 - z) < 30) parked.push(shape.round(cars[i] / 10, cars[i + 1] / 10, 2.3));
    const built = level.plats.filter((o) => hypot(o.x - x, o.z - z) < 40).map((o) => shape.box(o, o.kind === 'hall' || o.hall ? 5 : .5));
    const floor = new Floor(height, shape.round(x, z, 26), [...near, ...parked, ...built]);
    if (floor.holds(x, z)) out.push(new Passer(crowd, {x, z, yaw: r() * 6}, floor, r));
  }
  return out;
}

// ---------- everyone in one neighbourhood ----------
export class Population {
  constructor(level, scene, seed) {
    const r = rng(seed), people = new Crowd();
    this.people = people;
    this.scene = scene;
    this.all = [];
    this.add(...pigeons(level, r), ...Array.from({length: 7}, () => new Swift(r)), ...streetCats(level, r));
    this.all.push(...market(level, people, r), ...neighbours(level, people, r), ...promenade(level, people, r), ...street(level, people, r));
    scene.add(people.mesh);
    this.flocks = new Set(this.all.map((n) => n.flock).filter(Boolean));
  }
  add(...npcs) { for (const n of npcs) { this.all.push(n); this.scene.add(n.body.g); } return npcs[0]; }
  kitten(place, coat) { return this.add(new Kitten(place, coat)); }
  update(world, dt, t) {
    for (const f of this.flocks) f.alarm -= dt;
    for (const n of this.all) n.update(world, dt, t);
    this.people.draw();
  }
}
