// Every living thing on the way is an Npc: it senses the hero, picks a state, and acts on it.
// A kind of animal is a class with one method for each state. `populate` places the same kinds in every neighbourhood.
//
// The world an Npc sees (made in main.js):
//   hero   { p:[x,y,z], v:[x,y,z] }
//   view   { yaw, y }             where the camera looks
//   emit   (event, npc)           sounds and sparks are the game's business, not the animal's
import * as T from './three.js';
import {makeCat} from './cat.js';
import {inside, polyIn} from './city.js';
import {rng, clamp, lerp} from './world.js';
import {turnTo} from './sim.js';

const {sin, cos, PI, abs, hypot, min, max, floor, sign, atan2} = Math;
const MARGIN = .7; // how far from an edge an animal keeps

export class Npc {
  constructor(body, {x, y, z, yaw = 0, range = 60}) {
    this.body = body;
    this.pos = body.g.position.set(x, y, z);
    this.yaw = yaw;
    this.range = range;
    this.phase = (x * 7.3 + z * 3.1) % 6;
    this.enter(this.constructor.first);
  }
  enter(state) { this.state = state; this.clock = 0; }
  distance(p) { return hypot(p[0] - this.pos.x, p[2] - this.pos.z); }
  update(world, dt, t) {
    const d = this.near = this.distance(world.hero.p);
    if (!(this.body.g.visible = d < this.range)) return;
    this.clock += dt;
    this[this.state](world, dt, t + this.phase);
    this.body.g.rotation.y = this.yaw;
  }
}

// ---------- ground an animal may walk on ----------
// A flat place with a border, minus whatever stands on it.
class Ground {
  constructor(y, holds, things) { this.y = y; this.border = holds; this.things = things; }
  holds(x, z) { return this.border(x, z) && !this.things.some((o) => o(x, z)); }
}
const local = (q, x, z) => { const X = x - q.x, Z = z - q.z; return [X * q.c - Z * q.s, X * q.s + Z * q.c]; };
const onPlat = (q, grow) => (x, z) => { const [a, b] = local(q, x, z); return abs(a) < q.hx + grow && abs(b) < q.hz + grow; };
const onRound = (f, grow) => (x, z) => hypot(x - f.x, z - f.z) < f.r + grow;

function groundFor(level, y, border, own) {
  const close = (v) => abs(v - y) < 2.4;
  return new Ground(y, border, [
    ...level.plats.filter((q) => q !== own && close(q.y) && hypot(q.x - own.x, q.z - own.z) < 60).map((q) => onPlat(q, .45)),
    ...level.fx.filter((f) => f.t === 'solid' && close(f.y) && hypot(f.x - own.x, f.z - own.z) < 60).map((f) => onRound(f, .4)),
  ]);
}

// ---------- pigeons: peck, take fright together, circle, and come back when it is quiet ----------
const feather = (() => {
  const body = new T.SphereGeometry(1, 12, 9).scale(.075, .07, .17), p = body.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const back = max(0, p.getZ(i) - .05);
    p.setX(i, p.getX(i) * (1 - back * 4));
    p.setY(i, p.getY(i) * (1 - back * 4.6));
  }
  const head = new T.SphereGeometry(.048, 10, 8).translate(0, .085, -.15);
  const wing = (side) => {
    const s = new T.Shape();
    s.moveTo(0, -.09);
    s.quadraticCurveTo(side * .2, -.15, side * .38, .02);
    s.quadraticCurveTo(side * .22, .12, 0, .1);
    return new T.ShapeGeometry(s, 5).rotateX(PI / 2).scale(1, 1, -1);
  };
  const parts = {body, head, wings: [wing(-1), wing(1)]};
  for (const g of [body, head, ...parts.wings]) { g.keep = true; g.computeVertexNormals(); }
  return parts;
})();

function birdBody(color, scale) {
  const g = new T.Group();
  const coat = new T.MeshStandardMaterial({color, roughness: .8, side: T.DoubleSide});
  const neck = new T.MeshStandardMaterial({color: new T.Color(color).multiplyScalar(.6), roughness: .45, metalness: .2});
  const wings = feather.wings.map((w) => { const m = new T.Mesh(w, coat); m.position.y = .035; return m; });
  g.add(new T.Mesh(feather.body, coat), new T.Mesh(feather.head, neck), ...wings);
  g.children.forEach((c) => { c.castShadow = true; });
  g.scale.set(...scale);
  return {
    g,
    fold() { wings.forEach((w, i) => { const s = i ? 1 : -1; w.scale.x = .32; w.rotation.set(0, s * 1.25, -s * .25); }); },
    flap(a) { wings.forEach((w, i) => { w.scale.x = 1; w.rotation.set(0, 0, i ? a : -a); }); },
  };
}

class Pigeon extends Npc {
  static first = 'peck';
  constructor(place, color, flock) {
    super(birdBody(color, [1.55, 1.55, 1.55]), {...place, range: 90});
    this.home = this.pos.clone();
    this.flock = flock;
    this.nerve = (this.phase / 6 + 1) % 1 * .35; // not all of them jump at once
    this.v = new T.Vector3();
  }
  peck({hero, emit}, dt, t) {
    const {g} = this.body, mood = sin(t * 1.3);
    this.body.fold();
    g.rotation.set(mood > .6 ? .55 * abs(sin(t * 9)) : 0, this.yaw, 0);
    if (mood < -.7 && this.pos.distanceTo(this.home) < .8) this.pos.addScaledVector(new T.Vector3(-sin(this.yaw), 0, -cos(this.yaw)), dt * .4);
    else if (mood > .97) this.yaw += dt * 2;
    if (this.near < 5.2 && abs(this.pos.y - hero.p[1]) < 5 && this.flock.alarm <= 0) { this.flock.alarm = 1.2; emit('flutter', this); }
    if (this.flock.alarm > 0 && this.flock.alarm < 1.2 - this.nerve) {
      const away = 2.5 / max(this.near, .1);
      this.v.set((this.pos.x - hero.p[0]) * away, 4.4, (this.pos.z - hero.p[2]) * away);
      this.enter('fly');
    }
  }
  fly(world, dt, t) {
    this.v.y += dt * (this.clock < 2.5 ? 1.4 : -1.2);
    const a = atan2(this.v.x, this.v.z) + dt * .7, s = min(11, hypot(this.v.x, this.v.z) + dt * 4);
    this.v.set(sin(a) * s, this.v.y, cos(a) * s);
    this.wing(dt, t);
    if (this.clock > 7) this.enter(this.quiet(world) ? 'comeHome' : 'fly');
  }
  comeHome(world, dt, t) {
    const to = this.home.clone().sub(this.pos), d = to.length();
    if (d < .25) { this.pos.copy(this.home); this.v.set(0, 0, 0); this.enter('peck'); return; }
    this.v.lerp(to.multiplyScalar(min(9, 1 + d * .9) / d), min(1, dt * 2.5));
    this.wing(dt, t);
    if (d < 9 && !this.quiet(world)) { this.v.y = 4; this.enter('fly'); }
  }
  quiet({hero}) { return hypot(hero.p[0] - this.home.x, hero.p[2] - this.home.z) > 13; }
  wing(dt, t) {
    this.pos.addScaledVector(this.v, dt);
    this.yaw = atan2(-this.v.x, -this.v.z);
    this.body.g.rotation.set(-.35 * clamp(this.v.y, -1, 1), this.yaw, .2);
    this.body.flap(sin(t * 34) * .95 + .15);
  }
}

// ---------- swifts: high circles around the hero ----------
class Swift extends Npc {
  static first = 'circle';
  constructor(r) {
    super(birdBody(0x3a3230, [2.4, 1.8, 1.7]), {x: 0, y: 0, z: 0, range: Infinity});
    Object.assign(this, {radius: 18 + r() * 26, height: 17 + r() * 14, angle: r() * 6, speed: .35 + r() * .25});
  }
  circle({hero, view}, dt, t) {
    const a = this.angle += dt * this.speed, r = this.radius;
    this.pos.set(hero.p[0] - sin(view.yaw) * 30 + cos(a) * r, view.y + this.height + sin(t * .5 + r) * 3, hero.p[2] - cos(view.yaw) * 30 + sin(a) * r);
    this.yaw = PI - a;
    this.body.g.rotation.set(0, this.yaw, .5);
    this.body.flap(sin(t * 21 + r) * .5 * (sin(t * .8 + r) > .1 ? 1 : .08));
  }
}

// ---------- street cats: rest, stroll, come to meet the hero, run along, and jump out of the way ----------
class StreetCat extends Npc {
  static first = 'rest';
  constructor(place, ground, coat, r) {
    super(makeCat({coat, scarf: false, low: true, layers: 6}), {...place, range: 48});
    Object.assign(this, {ground, r, speed: 0, patience: 2 + r() * 5, voice: .85 + r() * .4, shy: 0});
  }
  update(world, dt, t) {
    this.shy = max(0, this.shy - dt);
    this.look = this.near < 15 ? this.towards(world.hero.p) : null;
    super.update(world, dt, t);
    if (!this.body.g.visible) return;
    this.body.detail(this.near > 14 ? 3 : 1);
    this.body.pose(dt, {speed: this.speed, yaw: this.yaw, st: 'ground', sit: this.speed < .2 && this.state !== 'dodge', look: this.look, t: t + this.phase});
  }
  // the head's turn to a point, or nothing when it is behind the back
  towards(p) {
    const a = (atan2(this.pos.x - p[0], this.pos.z - p[2]) - this.yaw + PI * 5) % (2 * PI) - PI;
    return abs(a) < 2 ? [a * .7, .1] : null;
  }
  // one step to a point; false when something is in the way
  walk(x, z, top, dt) {
    const dx = x - this.pos.x, dz = z - this.pos.z, d = hypot(dx, dz);
    this.speed = lerp(this.speed, min(top, d * 2.4), min(1, dt * 7));
    this.yaw = turnTo(this.yaw, atan2(-dx, -dz), dt * 8);
    const nx = this.pos.x - sin(this.yaw) * this.speed * dt, nz = this.pos.z - cos(this.yaw) * this.speed * dt;
    if (!this.ground.holds(nx, nz)) { this.speed = 0; return false; }
    this.pos.x = nx; this.pos.z = nz;
    return d > .25;
  }
  still(dt) { this.speed = lerp(this.speed, 0, min(1, dt * 9)); }
  sees({hero}) { return this.near < 11 && abs(hero.p[1] - this.pos.y) < 4 && !this.shy; }
  startled({hero}) { return this.near < 1.3 && abs(hero.p[1] - this.pos.y) < 1 && hypot(hero.v[0], hero.v[2]) > 3; }

  rest(world, dt) {
    this.still(dt);
    if (this.startled(world)) return this.enter('dodge');
    if (this.sees(world)) { world.emit('greet', this); return this.enter('meet'); }
    if (this.clock > this.patience) {
      const a = this.r() * 2 * PI, d = 1.5 + this.r() * 4;
      this.goal = [this.pos.x + sin(a) * d, this.pos.z + cos(a) * d];
      this.enter('stroll');
    }
  }
  stroll(world, dt) {
    if (this.startled(world)) return this.enter('dodge');
    if (this.sees(world)) return this.enter('rest');
    if (!this.walk(...this.goal, 1.3, dt) || this.clock > 7) { this.patience = 2 + this.r() * 6; this.enter('rest'); }
  }
  // beside the hero, on its own ground, as far as the ground goes
  meet(world, dt) {
    const {p, v} = world.hero;
    if (this.startled(world)) return this.enter('dodge');
    if (this.near > 15 || this.clock > 14) { this.shy = 8; return this.enter('rest'); }
    const k = 1.5 / max(this.near, .01), x = p[0] + v[0] * .25 + (this.pos.x - p[0]) * k, z = p[2] + v[2] * .25 + (this.pos.z - p[2]) * k;
    if (this.near < 1.9) { this.still(dt); this.yaw = turnTo(this.yaw, atan2(this.pos.x - p[0], this.pos.z - p[2]), dt * 4); } else if (!this.walk(x, z, 6.4, dt)) this.yaw = turnTo(this.yaw, atan2(this.pos.x - p[0], this.pos.z - p[2]), dt * 5);
  }
  dodge(world, dt) {
    const {p} = world.hero, d = max(this.near, .05), x = this.pos.x + (this.pos.x - p[0]) / d * 5 * dt, z = this.pos.z + (this.pos.z - p[2]) / d * 5 * dt;
    this.speed = 5;
    if (this.ground.holds(x, z)) { this.pos.x = x; this.pos.z = z; }
    this.pos.y = this.ground.y + sin(min(1, this.clock / .3) * PI) * .45;
    if (this.clock >= .3) { this.pos.y = this.ground.y; this.speed = 0; this.enter('rest'); this.shy = 1.5; }
  }
}

// ---------- who lives in a neighbourhood ----------
const PIGEONS = [0x9a9aa4, 0x7c808c, 0xb8b0a8, 0xd8d2c8];
const at = (q, a, b) => ({x: q.x + a * q.c + b * q.s, z: q.z - a * q.s + b * q.c});

function pigeons(level, r, flocks = 4, size = 5) {
  const roofs = level.plats.filter((q, i) => q.kind === 'roof' && i > 3 && !q.side && q !== level.goal), out = [];
  for (let k = 0; k < flocks; k++) {
    const q = roofs[floor((k + .4 + r() * .4) / flocks * roofs.length)], side = r() < .5 ? 1 : -1, flock = {alarm: 0};
    for (let j = 0; q && j < size; j++) out.push(new Pigeon({...at(q, side * (.55 + r() * .35) * q.hx, (r() - .5) * q.hz * 1.1), y: q.y + .13, yaw: r() * 6}, PIGEONS[floor(r() * 4)], flock));
  }
  return out;
}

// cats live on the real roofs beside the way; where there are none, on a wide roof of the way itself
function streetCats(level, r, count = 6) {
  const out = [], {route} = level;
  for (let k = 0; k < count; k++) {
    const place = beside(level, r, route, (k + .3) / count, (k + 1.1) / count);
    if (place) out.push(new StreetCat({...place.at, y: place.ground.y, yaw: r() * 6}, place.ground, 1 + k % 4, r));
  }
  return out;
}
function beside(level, r, route, from, to) {
  for (let tries = 0; tries < 60; tries++) {
    const q = route[min(route.length - 1, floor(lerp(from, to, r()) * route.length))], a = r() * 2 * PI, d = 3.5 + r() * 6, x = q[0] + sin(a) * d, z = q[2] + cos(a) * d;
    const roof = level.realRoofs.find((o) => o.y < q[1] + 1.2 && o.y > q[1] - 5 && hypot(o.cx - x, o.cz - z) < o.r && inside(o.p, x, z));
    if (!roof) continue;
    const ground = groundFor(level, roof.y, (u, v) => inside(roof.p, u, v) && polyIn(roof.p, u, v) > MARGIN, {x, z});
    if (ground.holds(x, z)) return {at: {x, z}, ground};
  }
  const wide = level.plats.filter((q) => q.kind === 'roof' && q.hx > 1.8 && !q.climb && q !== level.goal), q = wide[floor(lerp(from, min(1, to), r()) * (wide.length - 1))];
  if (!q) return null;
  const spot = at(q, (r() < .5 ? 1 : -1) * (q.hx - .9), (r() - .5) * q.hz), ground = groundFor(level, q.y, onPlat(q, -MARGIN), q);
  return ground.holds(spot.x, spot.z) ? {at: spot, ground} : null;
}

export class Population {
  constructor(level, scene, seed) {
    const r = rng(seed);
    this.all = [...pigeons(level, r), ...Array.from({length: 7}, () => new Swift(r)), ...streetCats(level, r)];
    this.flocks = new Set(this.all.map((n) => n.flock).filter(Boolean));
    this.all.forEach((n) => scene.add(n.body.g));
  }
  update(world, dt, t) {
    for (const f of this.flocks) f.alarm -= dt;
    for (const n of this.all) n.update(world, dt, t);
  }
}
