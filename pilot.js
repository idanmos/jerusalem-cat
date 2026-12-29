// The cat runs by itself. The pilot looks ahead along the way and says where to run; the player only chooses the side
// (`lane`, in metres from the middle of the way: left, middle or right) and when to jump.
import {clamp, lerp} from './world.js';

const {hypot, min, max, abs, sign, round} = Math;
const LANE = 2.1, LOOK = 2.2, EDGE = .42, WAIT = .9; // metres ahead; space kept from an edge; a breath before the run begins

export class Pilot {
  constructor(sim) {
    this.sim = sim;
    this.lane = 0;
    this.room = 3;     // how far to the side there is something to stand on
    this.rest = WAIT;
    this.leg = 0;
    this.out = 0;      // seconds left of a wish to leave the way, towards a hidden roof
    this.waiting = false; // the cat stands and waits for the player's jump
  }
  // the player's hand: one lane to the side. From the last lane it means off the way
  step(d) {
    const to = round(this.lane / LANE) + d;
    if (abs(to) > 1) this.out = 1.2; else this.lane = to * LANE;
  }
  // after a fall: a short rest, in the middle
  restart() { this.rest = .45; this.lane = 0; this.train = null; }

  // where to run now, as {x, z} in the world, no longer than 1. `brake` stops the cat
  steer(dt, brake) {
    const {sim} = this;
    this.waiting = false;
    this.rest -= dt;
    this.out -= dt;
    if (sim.st === 'line') return this.lean();
    if (this.rest > 0 || brake && sim.st === 'ground') return {x: 0, z: 0};
    if (sim.car) this.train = sim.car;
    else if (sim.st === 'ground') this.train = null;
    if (this.train) return this.onTrain(dt);
    if (sim.on?.side) return this.offSide();
    const secret = this.sideRoof();
    return secret ? this.towards(secret.x, secret.z) : this.onWay(dt);
  }
  towards(x, z) { const {p} = this.sim, a = x - p[0], b = z - p[2], d = hypot(a, b) || 1; return {x: a / d, z: b / d}; }

  // ---------- roofs, terraces, stones ----------
  onWay(dt) {
    const {sim} = this, {line} = sim.L, {p} = sim;
    // the nearest place on the middle line, never far from the last one
    while (this.leg < line.length - 2 && line[this.leg + 1].s <= sim.s) this.leg++;
    let best = 1e9, at = 0;
    for (let i = max(0, this.leg - 3); i < min(line.length - 1, this.leg + 6); i++) {
      const [a, c] = [line[i], line[i + 1]], x = c[0] - a[0], z = c[2] - a[2], t = clamp(((p[0] - a[0]) * x + (p[2] - a[2]) * z) / (x * x + z * z || 1)), d = hypot(p[0] - a[0] - x * t, p[2] - a[2] - z * t) + abs(p[1] - lerp(a[1], c[1], t)) * .3;
      if (d < best) { best = d; at = i; this.t = t; }
    }
    this.leg = at;
    const q = this.ahead(LOOK), n = this.ahead(LOOK + 1.5), dx = n[0] - q[0], dz = n[1] - q[1], l = hypot(dx, dz) || 1;
    this.room = lerp(this.room, this.width(q), min(1, dt * 9));
    const side = clamp(this.lane, -this.room, this.room);
    return this.towards(q[0] - dz / l * side, q[1] + dx / l * side);
  }
  ahead(d) {
    const {line} = this.sim.L;
    for (let i = this.leg, t = this.t; ; i++, t = 0) {
      const [a, c] = [line[i], line[i + 1]], long = hypot(c[0] - a[0], c[2] - a[2]), left = long * (1 - t);
      if (d <= left || i === line.length - 2) { const k = t + d / (long || 1); return [lerp(a[0], c[0], k), lerp(a[2], c[2], k)]; }
      d -= left;
    }
  }
  // half the width of what lies at a point of the way
  width([x, z]) {
    let best = 4, room = this.room;
    for (const q of this.sim.L.plats) {
      if (q.kind === 'crate' || q.kind === 'dome' || q.side || abs(q.x - x) + abs(q.z - z) > 40) continue;
      const a = x - q.x, b = z - q.z, d = max(abs(a * q.s + b * q.c) - q.hz, 0) + max(abs(a * q.c - b * q.s) - q.hx, 0);
      if (d < best) { best = d; room = max(.3, q.hx - EDGE); }
    }
    // a basket, a ring and a rising wind stand in the middle: the cat comes to them by itself
    const {lines, fx} = this.sim.L;
    if (lines.some(({a}) => hypot(a[0] - x, a[2] - z) < 5)) return min(room, .4);
    if (fx.some((f) => (f.t === 'ring' || f.t === 'wind') && hypot(f.x - x, f.z - z) < 4)) return min(room, 1.2);
    return room;
  }

  // ---------- a small roof beside the way, reached by a jump from the edge ----------
  sideRoof() {
    const {sim} = this, {p} = sim;
    if (sim.st !== 'air') return this.aim = null;
    if (this.out <= 0) return this.aim;
    return this.aim ||= sim.L.plats.find((q) => {
      if (!q.side || hypot(q.x - p[0], q.z - p[2]) > 11) return false;
      const a = q.x - p[0], b = q.z - p[2], across = a * q.c - b * q.s, along = -(a * q.s + b * q.c);
      return sign(across) === sign(this.lane) && along > -2 && along < 8;
    });
  }
  offSide() { this.waiting = true; this.aim = null; this.lane = 0; return {x: 0, z: 0}; }

  // ---------- trains: run to the front, wait there, and jump when the next one can be reached ----------
  onTrain(dt) {
    const {sim} = this, {cars, pos, travel} = this.train.train, air = sim.st === 'air';
    let car = this.train, [lx, lz] = sim.local(car);
    if (air && lz < -car.hz && car !== cars.at(-1)) { car = this.train = cars[cars.indexOf(car) + 1]; [lx, lz] = sim.local(car); }
    this.room = lerp(this.room, car.hx - .3, min(1, dt * 9));
    const front = car === cars.at(-1), near = pos > travel - 14, next = near && this.nextCar(car), there = pos > travel - .6;
    if (air && front && (next || there && !this.follows(car))) {
      if (!next) return this.onWay(dt);
      const [, z] = sim.local(next), k = clamp(z - 3, -next.hz + 1, next.hz - 1);
      return this.towards(next.x + k * next.s, next.z + k * next.c);
    }
    // in the frame of the car: to the side the player chose, and ahead until the front
    const stop = -car.hz + 1.3, x = (clamp(this.lane, -this.room, this.room) - lx) / 1.1, z = front ? clamp((stop - lz) / 1.6, -1, 1) : -1, l = max(1, hypot(x, z));
    this.waiting = front && !air && lz < stop + 1.5 && Boolean(next || there);
    return {x: (x * car.c + z * car.s) / l, z: (-x * car.s + z * car.c) / l};
  }
  // the next train of this ride, if there is one
  follows({train}) { const {trains} = this.sim.L, t = trains[trains.indexOf(train) + 1], [a, b] = [train.cars.at(-1), t?.cars[0]]; return b && !t.solo && hypot(a.x - b.x, a.z - b.z) < 60 ? t : null; }
  nextCar(car) {
    const {p} = this.sim, t = this.follows(car);
    if (!t || car.train.solo) return null;
    const near = t.cars.map((q) => [hypot(q.x - p[0], q.z - p[2]), q]).sort((a, b) => a[0] - b[0])[0];
    return near[0] < 11 ? near[1] : null;
  }

  // ---------- in the basket the same movement swings it ----------
  lean() {
    const {ln: {a, b, len}} = this.sim, k = clamp(this.lane / 1.7, -1, 1);
    this.room = 2.4;
    return {x: -(b[2] - a[2]) / len * k, z: (b[0] - a[0]) / len * k};
  }
}
