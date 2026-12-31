// The pilot knows the way: it says which direction is ahead. Everything else is the player's. With strokes the cat runs by itself
// and the player chooses the side (`lane`, in metres from the middle of the way) and when to jump. With the joystick (`push`)
// the cat goes ahead, back and aside only as far as it is pushed, and stays where it was left.
import {clamp, lerp} from './world.js';

const {hypot, min, max, abs, sign, round} = Math;
const LANE = 2.1, LOOK = 2.4, EDGE = .42, WAIT = .6; // metres ahead; space kept from an edge; a breath before the run begins
const TURN = .85, OFF = 1.15;                          // the most the cat turns aside from the way, and when it is far off it
const EASE = {ground: 7.8, air: 5.4, glide: 4.2};       // how soon a new lane is reached: softer without a footing, softest in a glide
const RUN = 8.5, SIDE = 5.2;                            // the joystick: full speed ahead, and aside (m/s)
const SOFT = 44, HOLD = 8;                             // the most the cat is hurried (m/s2), and how firmly it keeps to its line

// the line the cat follows from lane to lane: it leaves at once, and slows down before it arrives
class Drift {
  constructor() { this.ease = EASE.ground; this.set(0); }
  set(x) { this.x = x; this.v = 0; }
  // answers how fast to go sideways, for a cat that is `here`
  to(lane, here, dt, how = 'ground') {
    const e = this.ease = lerp(this.ease, EASE[how], min(1, dt * 12));
    if (abs(here - this.x) > 1.2) this.set(here); // after a fall or a bump it starts again from the cat
    this.v += clamp(e * e * (lane - this.x) - 2 * e * this.v, -SOFT, SOFT) * dt;
    this.x += this.v * dt;
    return this.v + (this.x - here) * HOLD;
  }
}

export class Pilot {
  constructor(sim) {
    this.sim = sim;
    this.lane = 0;
    this.drift = new Drift;
    this.room = 3;     // how far to the side there is something to stand on
    this.rest = WAIT;
    this.leg = 0;
    this.out = 0;      // seconds left of a wish to leave the way, towards a hidden roof
    this.waiting = false; // the cat stands and waits for the player's jump
  }
  // the player's hand: one lane to the side. From the last lane it means off the way
  step(d) {
    const to = [-LANE, 0, LANE].filter((x) => (x - this.lane) * d > .3).sort((a, b) => (a - b) * d)[0];
    if (to === undefined || abs(to) > this.room + 1) this.out = 1.2;
    if (to !== undefined) this.lane = to;
  }
  // after a fall: a short rest, in the middle
  restart() { this.rest = .12; this.lane = 0; this.train = null; }

  // where to run now, as {x, z} in the world, no longer than 1. `brake` stops the cat; `push` is the joystick, {side, ahead} from -1 to 1
  steer(dt, brake, push = null) {
    this.push = push;
    const {sim} = this;
    this.waiting = false;
    this.side = null;
    this.rest -= dt;
    this.out -= dt;
    if (sim.st === 'line') return this.lean();
    if (push) this.slide(dt); else if (this.rest > 0 || brake && sim.st === 'ground') return {x: 0, z: 0};
    if (sim.car) this.train = sim.car;
    else if (sim.st === 'ground') this.train = null;
    if (this.train) return this.onTrain(dt);
    if (sim.on?.side) return this.offSide(dt);
    const secret = this.sideRoof();
    return secret ? this.towards(secret.x, secret.z) : this.onWay(dt);
  }
  // the joystick moves the line itself, so the cat stays where the thumb left it
  slide(dt) {
    const {side, place} = this.push;
    // tilting the phone: straight to a place across the way
    if (place) { if (abs(side) > .97) this.out = .3; this.lane = lerp(this.lane, side * this.room, min(1, dt * 8)); return; }
    if (abs(side) > .5 && abs(this.lane) > this.room - .1 && side * this.lane > 0) this.out = .3;
    // let go, it comes to rest soon after
    const to = side ? this.lane + side * SIDE * dt : lerp(this.lane, this.drift.x + this.drift.v * .1, min(1, dt * 14));
    this.lane = clamp(to, -this.room, this.room);
  }
  // on a narrow roof the line comes in with the roof, and does not go out again by itself
  keep() { if (this.sim.st === 'ground' && abs(this.lane) > this.room + .05) this.lane = sign(this.lane) * this.room; }
  // the joystick's share of the speed ahead, and what is needed aside
  drive(fx, fz, aside) {
    const {ahead} = this.push, on = (ahead > 0 ? ahead : ahead * .45) * RUN, l = hypot(on, aside);
    if (l < .15) return {x: 0, z: 0};
    return {x: (fx * on - fz * aside) / l, z: (fz * on + fx * aside) / l, speed: min(1.3, l / RUN), ahead: ahead < 0 ? undefined : [fx, fz]};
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
    // always forward along the way, turned a little towards the lane: never at a point, which the cat could circle
    const a = this.ahead(.2), q = this.ahead(LOOK), dx = q[0] - a[0], dz = q[1] - a[1], l = hypot(dx, dz) || 1, fx = dx / l, fz = dz / l;
    this.room = lerp(this.room, this.width(q), min(1, dt * 9));
    this.keep();
    const n = line[at], m = line[at + 1], here = (p[0] - lerp(n[0], m[0], this.t)) * -fz + (p[2] - lerp(n[2], m[2], this.t)) * fx;
    const miss = clamp(this.lane, -this.room, this.room) - here, most = abs(miss) > 3.2 ? OFF : TURN, speed = max(6, sim.v[0] * fx + sim.v[2] * fz), turn = clamp(Math.atan(this.drift.to(here + miss, here, dt, sim.gliding ? 'glide' : sim.st === 'air' ? 'air' : 'ground') / speed), -most, most), c = Math.cos(turn), k = Math.sin(turn);
    this.side = {off: here, x: -fz, z: fx}; // how far to the right of the middle, and which way that is
    if (this.push) return this.drive(fx, fz, speed * Math.tan(turn));
    // `pace` keeps the speed ahead the same while the cat crosses over
    return {x: fx * c - fz * k, z: fz * c + fx * k, pace: min(1.5, 1 / c), ahead: [fx, fz]};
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
  // on the hidden roof the cat waits; the player's jump takes it back to the way
  offSide(dt) {
    this.aim = null;
    this.lane = 0;
    this.waiting = true;
    return {x: 0, z: 0};
  }

  // ---------- trains: run to the front, wait there, and jump when the next one can be reached ----------
  onTrain(dt) {
    const {sim} = this, {cars, pos, travel} = this.train.train, air = sim.st === 'air';
    let car = this.train, [lx, lz] = sim.local(car);
    if (air && lz < -car.hz && car !== cars.at(-1)) { car = this.train = cars[cars.indexOf(car) + 1]; [lx, lz] = sim.local(car); }
    this.room = lerp(this.room, car.hx - .3, min(1, dt * 9));
    const front = car === cars.at(-1), near = pos > travel - 14, next = near && this.nextCar(car), there = pos > travel - .6;
    if (air && front && (next || there && !this.follows(car))) {
      if (!next) return this.onWay(dt);
      // over to the next train: to its middle, and on in its direction, never round and back
      const [x, z] = sim.local(next);
      return this.inCar(next, -x / 1.2, z > next.hz ? -1 : z > 1 - next.hz ? -.8 : -.1);
    }
    // in the frame of the car: to the side the player chose, and ahead until the front
    const left = lz + car.hz - 1.3, end = front && left < 1.6;
    this.waiting = front && !air && left < 1.5 && Boolean(next || there);
    this.side = {off: lx, x: car.c, z: -car.s};
    return this.inCar(car, end ? 0 : this.drift.to(clamp(this.lane, -this.room, this.room), lx, dt, air ? 'air' : 'ground') / 8.5, (end ? -clamp(left / 1.6) : -1) * (this.push ? this.push.ahead : 1));
  }
  // a way to run, given in the frame of a car
  inCar(car, x, z) { const l = max(1, hypot(x, z)); return {x: (x * car.c + z * car.s) / l, z: (-x * car.s + z * car.c) / l}; }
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
    const {ln: {a, b, len}} = this.sim, k = this.push ? this.push.side : clamp(this.lane / 1.7, -1, 1);
    this.room = 2.4;
    return {x: -(b[2] - a[2]) / len * k, z: (b[0] - a[0]) / len * k};
  }
}
