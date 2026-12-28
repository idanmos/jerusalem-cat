// The light rail: tracks, trains that carry the cat, and the rides a level is built from.
// A train waits, leaves when the cat steps on it, and stops where the next one can be reached.
import * as T from './three.js';
import {Obstacles} from './obstacles.js';

const {sin, cos, PI, abs, hypot, min, max, sqrt, atan, atan2, round, floor} = Math;
export const CAR = {high: 3.55, half: 1.38, long: 11.4, gap: .9};

// ---------- a track: a line on the map with a height at every metre ----------
export class Track {
  // `own` is a track that is not on the map, so its rails have to be drawn
  constructor(points, height, own = false) {
    this.own = own;
    const raw = [[...points[0], 0]];
    for (const [x, z] of points.slice(1)) { const [a, b, s] = raw.at(-1), d = hypot(x - a, z - b); if (d > .05) raw.push([x, z, s + d]); }
    this.length = floor(raw.at(-1)[2]);
    let i = 0;
    const p = Array.from({length: this.length + 1}, (_, s) => { while (raw[i + 1][2] < s) i++; const [a, b] = [raw[i], raw[i + 1]], t = (s - a[2]) / (b[2] - a[2]); return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]; });
    // corners of the map and bumps of the terrain are rounded, as rails are
    const soft = (list, r) => list.map((_, k) => { const n = min(r, k, list.length - 1 - k); let v = 0; for (let j = -n; j <= n; j++) v += list[k + j]; return v / (2 * n + 1); });
    const x = soft(p.map((q) => q[0]), 5), z = soft(p.map((q) => q[1]), 5), y = soft(p.map((q) => height(...q)), 14);
    this.p = x.map((v, k) => [v, y[k], z[k]]);
  }
  at(s) {
    s = max(0, min(this.length - .001, s));
    const i = floor(s), t = s - i, a = this.p[i], b = this.p[i + 1], [x, y, z] = [0, 1, 2].map((k) => a[k] + (b[k] - a[k]) * t);
    return {x, y, z};
  }
  // where something `long` metres long stands: its middle, direction and slope
  place(s, long = 6) {
    const a = this.at(s - long / 2), b = this.at(s + long / 2), dx = b.x - a.x, dz = b.z - a.z, d = hypot(dx, dz) || 1;
    return {x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, z: (a.z + b.z) / 2, yaw: atan2(-dx, -dz), c: -dz / d, s: -dx / d, slope: (a.y - b.y) / d};
  }
  near(x, z) { let best = 0, d = 1e9; this.p.forEach((q, i) => { const e = (q[0] - x) ** 2 + (q[2] - z) ** 2; if (e < d) { d = e; best = i; } }); return best; }
}

// ---------- a train ----------
export class Train {
  // `rear` is where its end waits, `travel` how far it goes. `cars` are platforms the cat runs on
  constructor(track, {rear, cars, long, travel, top = 7.5, pull = 5.5}) {
    Object.assign(this, {track, long, travel, top, pull, rear, pos: 0, v: 0, hold: 0, load: []});
    this.solo = cars === 1;
    this.size = cars * long + (cars - 1) * CAR.gap;
    this.cars = Array.from({length: cars}, (_, i) => ({kind: 'car', train: this, off: long / 2 + i * (long + CAR.gap), hx: CAR.half, hz: long / 2, guard: 1, climb: i ? 0 : 1, ways: []}));
    this.set();
  }
  get front() { return this.rear + this.size + this.pos; }
  get last() { return this.rear + this.size + this.travel; }
  set() { for (const q of this.cars) { const p = this.track.place(this.rear + q.off + this.pos, this.long * .7); Object.assign(q, p, {b: p.y, y: p.y + CAR.high}); } }
  // things that ride along: anything with x, y, z
  take(car, things) { this.load.push(...things.map((o) => [car, o])); }
  // `rider` is the cat's place while it stands on this train
  step(dt, rider) {
    this.hold = rider ? 1.8 : this.hold - dt;
    const left = this.travel - this.pos;
    if (left < .02 || this.hold <= 0 && this.v <= 0) { this.v = 0; return; }
    this.v = max(.05, min(this.top, this.v + this.pull * dt, sqrt(2 * 5 * left)));
    const before = this.cars.map((q) => ({...q}));
    this.pos += min(this.v * dt, left);
    this.set();
    const move = (car, o) => {
      const a = before[this.cars.indexOf(car)], dx = o.x - a.x, dz = o.z - a.z, lx = dx * a.c - dz * a.s, lz = dx * a.s + dz * a.c;
      o.x = car.x + lx * car.c + lz * car.s; o.z = car.z - lx * car.s + lz * car.c;
      o.y += car.y + car.slope * lz - a.y - a.slope * lz;
      if ('yaw' in o) Object.assign(o, {yaw: car.yaw, c: car.c, s: car.s, b: car.y});
    };
    for (const [car, o] of this.load) if (!o.got) move(car, o);
    if (rider) move(rider.car, rider);
  }
}

// ---------- the rides, added to the level builder ----------
export const rides = {
  // one short train on a bridge of its own
  tram(len) {
    this.aim(len, .9);
    const y = this.y - .6, D = y - CAR.high;
    this.mark(); this.fwd(1.1); this.y = D;
    const track = new Track([this.at(0, 8), this.at(0, -len - 8)], () => D, true), long = 18;
    this.lay(track);
    this.train(new Train(track, {rear: 8, cars: 1, long, travel: len - long - .6, top: 12}));
    const [a, c] = this.at(0, -len / 2);
    this.plat({kind: 'deck', x: a, z: c, y: D, hx: 4, hz: len / 2, b: D - 1});
    this.route.push([this.x, y, this.z]);
    for (let i = 0; i < (len - long) / 4; i++) { const [u, v] = this.at(sin(i * .8) * .9, -long - 1 - i * 4); this.pom(u, y + 1 + (i % 4 === 3 ? 1.3 : 0), v); }
    this.fwd(len); this.y = D + 1; this.route.push([this.x, y, this.z]);
    return this;
  },
  // `count` trains one after the other on the two tracks of the map: each one stops beside the next
  ride(count, {cars = 3, travel = 32, overlap = 11} = {}) {
    this.tracks ||= this.D.tracks.map((l) => { const t = new Track(l, (x, z) => this.ground.raw(x, z)); this.lay(t); return t; });
    const ahead = (d) => { const [x, z] = this.at(0, -d); return this.tracks.map((t) => { const s = t.near(x, z), p = t.at(s); return {t, s, p, d: hypot(p.x - x, p.z - z)}; }).sort((a, b) => a.d - b.d)[0]; };
    // down an awning to the nearer track
    const to = ahead(10), drop = max(1, this.y - to.p.y - CAR.high - .5);
    this.yaw = atan2(this.x - to.p.x, this.z - to.p.z);
    this.slide(hypot(this.x - to.p.x, this.z - to.p.z) - .4, drop, true);
    let k = this.tracks.indexOf(to.t), rear = to.s + .9, train;
    for (let i = 0; i < count; i++, k = 1 - k) {
      train = this.train(new Train(this.tracks[k], {rear, cars, long: CAR.long, travel}), true);
      const from = i ? rear + overlap + 1 : rear + 2, upto = train.last - (i < count - 1 ? 5 : .5);
      for (let s = from; s < upto; s += 7) this.pass(train.track, s);
      this.pass(train.track, upto);
      this.lights(train.track, rear + train.size);
      // the end of this train, seen from the other track
      const e = train.track.at(train.last), other = this.tracks[1 - k];
      rear = other.near(e.x, e.z) - overlap;
    }
    const end = train.track.place(train.last);
    Object.assign(this, {x: end.x, z: end.z, y: end.y + CAR.high - .1, yaw: end.yaw});
    this.gi = this.g.reduce((b, q, i) => hypot(q[0] - this.x, q[1] - this.z) < hypot(this.g[b][0] - this.x, this.g[b][1] - this.z) ? i : b, 0);
    return this;
  },
  // the street lies as high as the rails
  lay(track) { for (let s = 0; s <= track.length; s += 4) { const p = track.at(s); this.ground.pin(p.x, p.z, p.y); } },
  pass(track, s) { const p = track.at(s); this.route.push([p.x, p.y + CAR.high, p.z]); },
  train(train, full) {
    (this.trains ||= []).push(train);
    train.cars.forEach((car, i) => {
      this.n++;
      this.plats.push(car);
      car.bins = this.load();
      this.fx.push({t: 'car', car, nose: [i === train.cars.length - 1, i === 0]});
      if (full) this.furnish(car, i);
    });
    return train;
  },
  // what stands on the roof of a car, and the fruit that shows the way around it
  furnish(car, i) {
    const spot = {x: 0, y: CAR.high, z: 0, yaw: 0, c: 1, s: 0}, r = this.r, things = [];
    const place = (lx, y, lz) => { const [x, z] = this.at(lx, lz, car); return {x, y: car.y + car.slope * lz + y, z}; };
    const kit = Object.assign(Object.create(this), {bin: () => car.bins, plat: (o) => { const p = {...o, ...place(o.x, o.y - CAR.high, o.z), yaw: car.yaw, c: car.c, s: car.s, slope: 0, b: car.y, train: car.train, car}; this.plats.push(p); things.push(p); }});
    this.carGoods ||= new Obstacles(kit);
    this.carGoods.b = kit;
    const {x, fruit} = this.carGoods.place(spot, 'car', CAR.half * 2 - .15, (r() - .5) * 2.4);
    car.ways.push({x, z: fruit[1][2]});
    for (const [lx, y, lz] of fruit) { const p = place(lx, y, lz), o = {t: 'pom', ...p, r: 1.25}; this.items.push(o); things.push(o); }
    // over the gap to the next car
    if (i < car.train.cars.length - 1) { const o = {t: 'pom', ...place(0, 2, -car.hz - CAR.gap / 2), r: 1.25}; this.items.push(o); things.push(o); }
    car.train.take(car, things);
  },
  // strings of lamps from house to house, high over the street
  lights(track, s) {
    const p = track.place(s), y = p.y + 9.4, B = this.bin(), w = 11, at = (t) => { const lx = (t - .5) * 2 * w; return new T.Vector3(p.x + lx * p.c, y - 1.5 * 4 * t * (1 - t), p.z - lx * p.s); };
    B.geo(new T.TubeGeometry(new T.CatmullRomCurve3([0, .25, .5, .75, 1].map(at)), 24, .018, 5), new T.Matrix4(), 0x2c3336, 'plain');
    for (let i = 1; i < 20; i++) B.geo(new T.SphereGeometry(.1, 10, 8), new T.Matrix4().setPosition(at(i / 20).add(new T.Vector3(0, -.14, 0))), 0xffe2a8, 'win');
  },
};

// ---------- how a car looks. `nose` says which ends, front and rear, are a driver's cabin ----------
const loft = (secs, prof, closed = true) => {
  const p = [], ix = [], n = prof.length;
  for (const [z, sx, sy] of secs) for (const [x, y] of prof) p.push(x * sx, .35 + (y - .35) * sy, z);
  for (let i = 0; i < secs.length - 1; i++) for (let j = 0; j < n - (closed ? 0 : 1); j++) { const a = i * n + j, b = i * n + (j + 1) % n; ix.push(a, b, a + n, b, b + n, a + n); }
  const g = new T.BufferGeometry();
  g.setAttribute('position', new T.Float32BufferAttribute(p, 3)); g.setIndex(ix); g.computeVertexNormals();
  return g;
};
// `load` holds what stands on its roof
export function carMesh(long, nose, load) {
  const b = load, H = CAR.high, h = long / 2, w = CAR.half, r = .42, prof = [], I = new T.Matrix4(), at = (x, y, z) => new T.Matrix4().makeTranslation(x, y, z);
  for (const [cx, cy, a0] of [[w - r, H - r, 0], [-w + r, H - r, PI / 2], [-w + .18, .53, PI], [w - .18, .53, PI * 1.5]]) for (let i = 0; i <= 6; i++) { const a = a0 + i * PI / 12, q = cy > 1 ? r : .18; prof.push([cx + cos(a) * q, cy + sin(a) * q]); }
  const cabin = [[0, .66, .72], [.16, .8, .84], [.45, .92, .94], [.95, .985, .99], [1.7, 1, 1]], flat = [[.12, .97, .98], [.2, 1, 1]];
  for (const s of [-1, 1]) {
    const isNose = nose[s < 0 ? 0 : 1];
    let sec = (isNose ? cabin : flat).map(([z, a, c]) => [s * (h - z), a, c]).concat([[0, 1, 1]]);
    if (s > 0) sec = sec.reverse();
    b.geo(loft(sec, prof), I, 0xe4e8ea, 'paint');
    for (const k of [-1, 1]) {
      const strip = (y0, y1, off, c, n) => { const q = [[k * (w + off), y0], [k * (w + off), (y0 + y1) / 2], [k * (w + off), y1]]; b.geo(loft(sec.filter(([z]) => abs(z) < h - .19), k > 0 ? q : q.reverse(), false), I, c, n); };
      strip(1.42, 2.6, .012, 0x1b242c, 'bronze'); strip(.72, .9, .012, 0x3f8fc4, 'paint');
      for (const z of long > 14 ? [.4, .61, .81] : [.42]) for (const e of [-.62, 0, .62]) b.geo(new T.BoxGeometry(.02, 1.5, .035), at(k * (w + .015), 1.86, s * h * z + e), 0x4a545c, 'plain');
    }
    if (isNose) { // a closed front, its upper part all glass, that also runs around the corners
      const face = (list, out) => { const g = new T.ShapeGeometry(new T.Shape(list.map(([x, y]) => new T.Vector2(x * .66, .35 + (y - .35) * .72)))); return s > 0 ? g.translate(0, 0, h + out) : g.rotateY(PI).translate(0, 0, -h - out); };
      const glass = prof.filter(([, y]) => y > 1.75), side = [[w, 1.75], [w, 2.2], [w, H - r - .1]];
      b.geo(face(prof, 0), I, 0xe4e8ea, 'paint');
      b.geo(face([[w, 1.75], ...glass, [-w, 1.75]].map(([x, y]) => [x * .985, y]), .012), I, 0x10181e, 'bronze');
      const round = cabin.slice(0, 4).map(([z, a, c]) => [s * (h - z), a * 1.008, c]);
      for (const k of [-1, 1]) b.geo(loft(s > 0 ? [...round].reverse() : round, (k > 0 ? side : [...side].reverse()).map(([x, y]) => [k * x, y]), false), I, 0x10181e, 'bronze');
      for (const k of [-1, 1]) { b.geo(new T.BoxGeometry(.34, .07, .05), at(k * .6, 1.05, s * h), 0xfff4dc, 'win'); b.geo(new T.BoxGeometry(.2, .05, .05), at(k * .67, .93, s * h), 0xc22d2a, 'paint'); }
      b.geo(new T.BoxGeometry(1.5, .28, .3), at(0, .46, s * (h + .02)), 0x2b3238, 'plain');
      b.geo(new T.BoxGeometry(.8, .16, .03), at(0, 2.36, s * (h + .02)), 0xffa83a, 'win');
    } else { // half of the bellows between two cars
      b.geo(new T.BoxGeometry(w * 1.94, H - .55, .1), at(0, (H + .1) / 2, s * (h - .14)), 0xcfd5d8, 'paint');
      for (let i = 0; i < 3; i++) b.geo(new T.BoxGeometry(w * (1.72 - i % 2 * .1), H - .95 - i % 2 * .1, .13), at(0, H / 2, s * (h + .02 + i * .16)), 0x2b3238, 'plain');
    }
    b.geo(new T.BoxGeometry(1.5, .02, 1.7), at(0, H + .004, s * h * .62), 0xb9c0c4, 'bronze');
    for (let i = 0; i < 8; i++) b.geo(new T.BoxGeometry(1.4, .012, .05), at(0, H + .018, s * h * .62 - .7 + i * .2), 0x6d767b, 'bronze');
    b.geo(new T.BoxGeometry(2.1, .42, 1.9), at(0, .3, s * h * .6), 0x2b3238, 'plain');
  }
  return b.mesh();
}
export function poseCar(m, car) { m.rotation.set(-atan(car.slope), car.yaw, 0, 'YXZ'); m.position.set(car.x, car.y - CAR.high, car.z); }
