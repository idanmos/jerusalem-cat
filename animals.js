// The animals of the city: pigeons, swifts, street cats, the kittens to bring home, and the dove that leads the way.
import * as T from './three.js';
import {makeCat} from './cat.js';
import {makeDove} from './dove.js';
import {clamp, lerp} from './world.js';
import {turnTo} from './sim.js';
import {Npc, Walker} from './npc.js';
import {Flock} from './scatter.js';

const {sin, cos, PI, abs, hypot, min, max, atan2} = Math;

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

function birdBody(color, scale, neckColor) {
  const g = new T.Group(), coat = new T.Color(color), neck = neckColor == null ? coat.clone().multiplyScalar(.6) : new T.Color(neckColor);
  const [body, head, ...wings] = [0, 1, 2, 3].map(() => new T.Object3D);
  for (const w of wings) w.position.y = .035;
  g.add(body, head, ...wings);
  g.scale.set(...scale);
  return {
    g, colors: [coat, neck, coat, coat].map((c) => c.toArray()),
    fold() { wings.forEach((w, i) => { const s = i ? 1 : -1; w.scale.x = .32; w.rotation.set(0, s * 1.25, -s * .25); }); },
    flap(a) { wings.forEach((w, i) => { w.scale.x = 1; w.rotation.set(0, 0, i ? a : -a); }); },
  };
}

// all the birds of a place, drawn together
const COAT = new T.MeshStandardMaterial({roughness: .8, side: T.DoubleSide}), NECK = new T.MeshStandardMaterial({roughness: .45, metalness: .2});
export class Birds extends Flock {
  constructor(birds) { super([[feather.body, COAT], [feather.head, NECK], ...feather.wings.map((w) => [w, COAT])]); for (const b of birds) this.add(b.body.g, b.body.colors); }
}

export class Pigeon extends Npc {
  static first = 'peck';
  constructor(place, {coat, neck, size = 1.55}, flock) {
    super(birdBody(coat, [size, size, size], neck), {...place, range: 90});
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

// ---------- ducks: drift on the water, and hurry away from splashes and paws ----------
export class Duck extends Npc {
  static first = 'drift';
  constructor(water, r) {
    const drake = r() < .5, [x, z] = water.spot();
    super(birdBody(drake ? 0xb9b4a8 : 0x8a6a48, [2.1, 2, 2.2], drake ? 0x1d5a3a : 0x6b4f34), {x, y: water.y - .02, z, yaw: r() * 6, range: 110});
    Object.assign(this, {water, r, speed: 0, goal: [x, z]});
    this.body.fold();
  }
  swim(top, dt) {
    const d = hypot(this.goal[0] - this.pos.x, this.goal[1] - this.pos.z);
    this.speed = lerp(this.speed, d > .6 ? top : 0, min(1, dt * 2));
    if (d > .6) this.yaw = turnTo(this.yaw, atan2(this.pos.x - this.goal[0], this.pos.z - this.goal[1]), dt * (top > 1 ? 5 : 1.4));
    const x = this.pos.x - sin(this.yaw) * this.speed * dt, z = this.pos.z - cos(this.yaw) * this.speed * dt;
    if (this.water.holds(x, z)) { this.pos.x = x; this.pos.z = z; } else this.goal = this.water.spot();
    return d > .6;
  }
  show(world, dt, t) { this.pos.y = this.water.y - .02 + sin(t * 1.9) * .015; this.body.g.rotation.x = this.dip || 0; }
  scared({hero, emit}) {
    if (this.near > 5 || hypot(hero.v[0], hero.v[2]) < 2) return false;
    const k = 14 / max(this.near, .3), x = this.pos.x + (this.pos.x - hero.p[0]) * k, z = this.pos.z + (this.pos.z - hero.p[2]) * k;
    this.goal = this.water.holds(x, z) ? [x, z] : this.water.spot();
    emit('flutter', this);
    this.enter('hurry');
    return true;
  }
  drift(world, dt, t) {
    this.body.fold();
    this.dip = lerp(this.dip || 0, sin(t * .5) > .86 ? .9 : 0, min(1, dt * 4)); // head under water, tail up
    if (this.scared(world)) return;
    if (!this.swim(.35, dt) && this.clock > 5) { this.goal = this.water.spot(this.pos, 9); this.clock = 0; }
  }
  hurry(world, dt, t) {
    this.dip = lerp(this.dip || 0, 0, min(1, dt * 9));
    this.body.flap(sin(t * 26) * .8 + .5);
    if (!this.swim(4.6, dt) || this.clock > 3) this.enter('drift');
  }
}

// ---------- swifts: high circles around the hero ----------
export class Swift extends Npc {
  static first = 'circle';
  constructor(r, {coat = 0x3a3230, neck, shape = [2.4, 1.8, 1.7], low = 0} = {}) {
    super(birdBody(coat, shape, neck), {x: 0, y: 0, z: 0, range: Infinity});
    Object.assign(this, {radius: 18 + r() * 26, height: (17 + r() * 14) * (1 - low), angle: r() * 6, speed: .35 + r() * .25});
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
export class StreetCat extends Walker {
  kin = true; // the hero is glad to see it
  static first = 'rest';
  constructor(place, floor, coat, r) {
    super(makeCat({coat, scarf: false, low: true, layers: 6}), {...place, range: 48}, floor);
    Object.assign(this, {r, patience: 2 + r() * 5, voice: .85 + r() * .4, shy: 0});
  }
  show(world, dt, t) {
    this.shy = max(0, this.shy - dt);
    const a = this.aside(world.hero.p), look = this.near < 15 && abs(a) < 2 ? [a * .7, .1] : null;
    this.body.detail(this.near > 14 ? 5 : this.near > 7 || world.thrift ? 2 : 1);
    this.body.pose(dt, {speed: this.speed, yaw: this.yaw, st: 'ground', sit: this.speed < .2 && this.state !== 'dodge', look, t});
  }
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
    if (this.near < 1.9) this.still(dt);
    if (this.near < 1.9 || !this.walk(x, z, 6.4, dt)) this.turn(p, dt);
  }
  dodge(world, dt) {
    const {p} = world.hero, base = this.floor.height(this.pos.x, this.pos.z), d = max(this.near, .05), x = this.pos.x + (this.pos.x - p[0]) / d * 5 * dt, z = this.pos.z + (this.pos.z - p[2]) / d * 5 * dt;
    this.speed = 5;
    if (this.floor.holds(x, z)) { this.pos.x = x; this.pos.z = z; }
    this.pos.y = base + sin(min(1, this.clock / .3) * PI) * .45;
    if (this.clock >= .3) { this.pos.y = base; this.speed = 0; this.enter('rest'); this.shy = 1.5; }
  }
}

// ---------- kittens: wait and call, then follow the hero home ----------
const SEAT = [[0, -.5, 0], [-.36, .3, .7], [.36, .3, -.7]];  // in the basket: aside, back, turn
const CIRCLE = [1.9, -1.9, 2.75];                            // around a hero at rest
export class Kitten extends Npc {
  kin = true; // the hero is glad to see it
  static first = 'wait';
  constructor(place, coat) {
    super(makeCat({coat, scarf: false, kit: true, layers: 9}), place);
    this.spot = place;
    this.next = 2 + this.phase / 2;
    this.goal = new T.Vector3();
  }
  // from now on it walks behind the hero, `rank` places back
  join(rank) { this.rank = rank; this.range = Infinity; this.enter('follow'); }
  wait(world, dt, t) {
    this.yaw = this.spot.yaw;
    this.body.pose(dt, {speed: 0, st: 'ground', sit: true, look: this.near < 14 ? [this.aside(world.hero.p) * .8, .15] : null, t});
    this.body.detail(this.near > 14 ? 5 : this.near > 7 || world.thrift ? 2 : 1);
    this.next -= dt;
    if (this.near < 26 && this.next < 0) { this.next = 3.5 + this.phase / 3; world.emit('call', this); }
  }
  follow(world, dt, t) {
    const {hero} = world, {g} = this.body, was = this.pos.clone();
    if (hero.st === 'line') return this.enter('ride');
    g.rotation.z = 0;
    const step = world.resting ? this.beside(world) : world.trail[min(world.trail.length - 1, (this.rank + 1) * 10)] || world.trail[0];
    const [x, y, z, , st] = step, far = hypot(x - was.x, z - was.z);
    this.pos.lerp(this.goal.set(x, y, z), min(1, dt * (far > 4 ? 5 : 11)));
    const h = max(dt, .001), speed = hypot(this.pos.x - was.x, this.pos.z - was.z) / h;
    if (speed > .5) this.yaw = turnTo(this.yaw, atan2(was.x - this.pos.x, was.z - this.pos.z), dt * 10);
    else if (world.home) this.yaw = turnTo(this.yaw, hero.face, dt * 4);
    this.body.pose(dt, {speed, yaw: this.yaw, st: st === 'air' ? 'air' : 'ground', vy: (this.pos.y - was.y) / h, sit: speed < .3, look: world.home ? [0, .1] : null, t});
  }
  // a place in the circle around the hero, on the same roof
  beside({hero, view, home, goal}) {
    const a = home ? hero.face + PI - CIRCLE[this.rank % 3] : view.yaw + CIRCLE[this.rank % 3], q = hero.on || goal;
    const X = hero.p[0] + sin(a) * 1.15 * this.body.g.scale.x - q.x, Z = hero.p[2] + cos(a) * 1.15 * this.body.g.scale.x - q.z;
    const lx = clamp(X * q.c - Z * q.s, -q.hx + .3, q.hx - .3), lz = clamp(X * q.s + Z * q.c, -q.hz + .3, q.hz - .3);
    return [q.x + lx * q.c + lz * q.s, hero.p[1], q.z - lx * q.s + lz * q.c, hero.face, 'ground'];
  }
  ride({hero}, dt, t) {
    if (hero.st !== 'line') { this.seated = false; return this.enter('follow'); }
    const [lx, lz, turn] = SEAT[this.rank % 3], s = sin(hero.face), c = cos(hero.face), {sw} = hero.ln;
    this.goal.set(hero.p[0] + lx * c + lz * s, hero.p[1] + .1 - lx * sin(sw) * .5, hero.p[2] - lx * s + lz * c);
    this.pos.lerp(this.goal, this.seated ? 1 : min(1, dt * 9));
    if (this.pos.distanceTo(this.goal) < .25) this.seated = true;
    this.yaw = turnTo(this.yaw, hero.face + turn, dt * 9);
    this.body.g.rotation.z = sw;
    this.body.pose(dt, {speed: 0, yaw: this.yaw, st: 'ground', sit: true, t});
  }
}

// ---------- the dove: leads the way, and carries the hero back after a fall ----------
export class Dove extends Npc {
  static first = 'lead';
  constructor() {
    super(makeDove(), {x: 0, y: 0, z: 0, range: Infinity});
    this.body.g.traverse((o) => { o.castShadow = o.isMesh; });
    this.goal = new T.Vector3();
  }
  lead({hero, lead: [x, y, z]}, dt, t) {
    if (hero.st === 'carry') return this.enter('carry');
    this.fly(dt, t, x + sin(t * .8) * 1.7, y + 2.9 + sin(t * 1.3) * .35, z + cos(t * .8) * 1.2);
  }
  carry({hero}, dt, t) {
    if (hero.st !== 'carry') return this.enter('lead');
    this.fly(dt, t, hero.p[0], hero.p[1] + 1.5, hero.p[2], {k: 160, c: 15, heavy: true});
  }
  fly(dt, t, x, y, z, how) { this.body.fly(dt, this.goal.set(x, y, z), t, how); this.yaw = this.body.g.rotation.y; }
}
