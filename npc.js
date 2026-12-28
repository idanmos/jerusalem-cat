// Every living thing in the game is an Npc: it senses the hero, picks a state, and acts on it.
// A kind is a class with one method for each state. The kinds are in animals.js and people.js; life.js places them.
//
// The world an Npc sees (made in main.js):
//   hero   the movement of the player's cat: { p, v, st, on, ln, face }
//   view   { yaw, y }             where the camera looks
//   trail  [[x, y, z, yaw, st]]   where the hero has been, newest first
//   resting, home                 the hero stands still; the hero has arrived
//   lead   [x, y, z]              the next point of the way
//   thrift                        true when the device needs a rest
//   emit   (event, npc)           sounds and sparks are the game's business, not the animal's
import {inside, polyIn} from './city.js';
import {lerp} from './world.js';
import {turnTo} from './sim.js';

const {sin, cos, PI, abs, hypot, min, atan2} = Math;

export class Npc {
  // a body is { g } with a position, a rotation and `visible`; the rest is between the kind and its body
  constructor(body, {x, y, z, yaw = 0, range = 60}) {
    this.body = body;
    this.pos = body.g.position.set(x, y, z);
    this.yaw = yaw;
    this.range = range;
    this.phase = abs(x * 7.3 + z * 3.1) % 6;
    this.enter(this.constructor.first);
  }
  enter(state) { this.state = state; this.clock = 0; }
  distance(p) { return hypot(p[0] - this.pos.x, p[2] - this.pos.z); }
  update(world, dt, t) {
    this.near = this.distance(world.hero.p);
    if (!(this.body.g.visible = this.near < this.range)) return;
    this.clock += dt;
    this[this.state](world, dt, t + this.phase);
    this.body.g.rotation.y = this.yaw;
    this.show?.(world, dt, t + this.phase);
  }
  // the yaw that faces a point, and how far the head must turn to see it
  facing(p) { return atan2(this.pos.x - p[0], this.pos.z - p[2]); }
  aside(p) { return (this.facing(p) - this.yaw + PI * 5) % (2 * PI) - PI; }
}

// an Npc with feet, on a floor it does not leave
export class Walker extends Npc {
  constructor(body, place, floor) {
    super(body, {...place, y: floor.height(place.x, place.z)});
    this.floor = floor;
    this.speed = 0;
  }
  still(dt) { this.speed = lerp(this.speed, 0, min(1, dt * 9)); }
  turn(p, dt, k = 4) { this.yaw = turnTo(this.yaw, this.facing(p), dt * k); }
  // one step to a point; false when it is there, or something is in the way
  walk(x, z, top, dt) {
    const d = hypot(x - this.pos.x, z - this.pos.z);
    this.speed = lerp(this.speed, min(top, d * 2.4), min(1, dt * 7));
    this.turn([x, 0, z], dt, 8);
    const nx = this.pos.x - sin(this.yaw) * this.speed * dt, nz = this.pos.z - cos(this.yaw) * this.speed * dt;
    if (!this.floor.holds(nx, nz)) { this.speed = 0; return false; }
    this.pos.set(nx, this.floor.height(nx, nz), nz);
    return d > .25;
  }
}

// ---------- floors ----------
// A floor has a height and a border, minus whatever stands on it. Shapes are functions of (x, z).
export class Floor {
  constructor(height, border, things = []) { this.height = height; this.border = border; this.things = things; }
  holds(x, z) { return this.border(x, z) && !this.things.some((thing) => thing(x, z)); }
}
export const at = (q, a, b) => ({x: q.x + a * q.c + b * q.s, z: q.z - a * q.s + b * q.c});
export const shape = {
  box: (q, grow = 0, hx = q.hx, hz = q.hz) => (x, z) => {
    const X = x - q.x, Z = z - q.z;
    return abs(X * q.c - Z * q.s) < hx + grow && abs(X * q.s + Z * q.c) < hz + grow;
  },
  round: (x0, z0, r) => (x, z) => hypot(x - x0, z - z0) < r,
  outline: (p, grow = 0) => (x, z) => grow > 0 ? inside(p, x, z) || polyIn(p, x, z) < grow : inside(p, x, z) && polyIn(p, x, z) > -grow,
};
