// record.js : plays the courses with the web game's own rules (sim.js, pilot.js, trains.js) and writes what was pressed and where the cat was.
// The Swift rules are given the same presses and must end up in the same places: `play Data/Courses run <recording>` in tools/linux.
// The course comes from Data/Courses, so both sides start from the same numbers. No browser is needed.
//   node ios/tools/record.js [course numbers…]      WEB=<commit or branch with the web game>, origin/main if left out
const fs = require('fs'), os = require('os'), path = require('path'), {execFileSync} = require('child_process'), {pathToFileURL} = require('url');
const here = __dirname, WEB = process.env.WEB || 'origin/main', only = process.argv.slice(2).map(Number);
const web = (f) => execFileSync('git', ['show', `${WEB}:${f}`], {cwd: here, encoding: 'utf8', maxBuffer: 1e8});

// the game's modules without the parts that draw
async function rules() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rules')), save = (f, t) => fs.writeFileSync(path.join(dir, f), t), line = (f, start) => web(f).split('\n').find((l) => l.startsWith(start));
  save('package.json', '{"type": "module"}');
  for (const f of ['sim.js', 'pilot.js', 'trains.js', 'course.js']) save(f, web(f));
  save('three.js', ''); save('obstacles.js', 'export class Obstacles {}');
  save('city.js', line('city.js', 'export const inside='));
  save('world.js', line('world.js', 'export const clamp=') + '\n' + line('world.js', 'export const linePt='));
  const load = (f) => import(pathToFileURL(path.join(dir, f)).href);
  return {...await load('sim.js'), ...await load('pilot.js'), ...await load('trains.js')};
}

// a course file as the level that the rules expect
function level(c, {Track, Train}) {
  const {cos, sin, hypot, max, floor, min} = Math, pairs = (a) => a.reduce((o, v, i) => (i % 2 ? o.at(-1).push(v) : o.push([v]), o), []);
  const tracks = c.tracks.map((t) => Object.assign(Object.create(Track.prototype), {p: t.reduce((o, v, i) => (i % 3 ? o.at(-1).push(v) : o.push([v]), o), []), length: t.length / 3 - 1}));
  const trains = c.trains.map((t) => new Train(tracks[t.track], t));
  const plats = c.plats.map((q) => {
    const o = {kind: q.kind, x: q.at[0], y: q.at[1], z: q.at[2], yaw: q.yaw, c: cos(q.yaw), s: sin(q.yaw), hx: q.half[0], hz: q.half[1], b: q.bottom, slope: q.slope || 0, peak: q.peak, dip: q.dip, r: q.radius, stop: q.stop, guard: q.guard, thin: q.thin, climb: q.climb, side: q.side, fx: {}};
    if (q.on) { const t = trains[q.on[0]], car = t.cars[q.on[1]]; Object.assign(o, {train: t, car}); t.take(car, [o]); }
    return o;
  });
  const lines = c.lines.map((l) => ({...l, len: hypot(l.b[0] - l.a[0], l.b[2] - l.a[2])})), count = {};
  const items = c.items.map((q) => {
    const o = {t: q.kind, x: q.at[0], y: q.at[1], z: q.at[2], r: q.reach, l: lines[q.line], i: count[q.kind] = (count[q.kind] ?? -1) + 1};
    if (q.on) trains[q.on[0]].take(trains[q.on[0]].cars[q.on[1]], [o]);
    return o;
  });
  const goal = plats[c.goal], squares = new Map(c.ground.map((g) => [g.x / 32 + ',' + g.z / 32, g]));
  const ground = {
    at(x, z) {
      const g = squares.get(floor(x / 32) + ',' + floor(z / 32));
      if (!g) return -99;
      const u = (x - g.x) / 2, v = (z - g.z) / 2, i = min(15, floor(u)), j = min(15, floor(v)), a = u - i, b = v - j, h = (i, j) => g.h[j * 17 + i] / 100;
      return (h(i, j) * (1 - a) + h(i + 1, j) * a) * (1 - b) + (h(i, j + 1) * (1 - a) + h(i + 1, j + 1) * a) * b;
    },
    water(x, z) {
      const g = squares.get(floor(x / 32) + ',' + floor(z / 32)), w = g?.w?.[floor((z - g.z) / 2 + .5) * 17 + floor((x - g.x) / 2 + .5)];
      return w == null ? null : w / 100;
    },
  };
  const route = c.way.map(([x, y, z, around]) => Object.assign([x, y, z], {around}));
  let s = 0;
  const S = route.map((p, i) => p.s = i ? s += hypot(p[0] - route[i - 1][0], p[2] - route[i - 1][2]) : 0);
  return {
    L: {glide: c.glide, skin: c.open && !c.street, street: c.street}, route, S, line: route.filter((p) => !p.around), goal, ground, trains: trains.length ? trains : undefined,
    plats: [...plats, ...trains.flatMap((t) => t.cars)],
    course: c.course.map((q) => { const p = pairs(q), x = p.reduce((n, a) => n + a[0], 0) / 4, z = p.reduce((n, a) => n + a[1], 0) / 4; return {p, x, z, r: max(...p.map((a) => hypot(a[0] - x, a[1] - z)))}; }),
    lines, items,
    fx: c.zones.map((f) => ({t: f.kind, x: f.at[0], y: f.at[1], z: f.at[2], yaw: f.yaw || 0, hx: f.half?.[0], hz: f.half?.[1], r: f.radius, h: f.high})),
    realRoofs: c.roofs.map((q) => { const p = pairs(q.p), x = p.reduce((n, a) => n + a[0], 0) / p.length, z = p.reduce((n, a) => n + a[1], 0) / p.length; return {y: q.y, p, cx: x, cz: z, r: max(...p.map((a) => hypot(a[0] - x, a[1] - z)))}; }),
  };
}

// A player with a mind of its own, always the same one: it looks for the way through, jumps at edges, and now and then does something silly.
function player(sim, pilot, how, seed) {
  const {hypot, abs, sign, max, min} = Math, L = sim.L;
  let hold = 0, whim = 0, off = 0, stop = 0;
  const random = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; };
  return () => {
    const p = sim.p, v = sim.v, l = hypot(v[0], v[2]) || 1, fx = v[0] / l, fz = v[2] / l, dt = 1 / 60, ground = sim.st === 'ground';
    const near = L.plats.filter((q) => abs(q.x - p[0]) + abs(q.z - p[2]) < 30);
    const on = (x, z) => near.some((q) => { const a = x - q.x, b = z - q.z; return q.kind !== 'crate' && abs(a * q.c - b * q.s) < q.hx && abs(a * q.s + b * q.c) < q.hz && abs(q.y + q.slope * (a * q.s + b * q.c) - p[1]) < .9; });
    const crate = near.some((q) => { const a = q.x - p[0], b = q.z - p[2], f = a * fx + b * fz; return q.kind === 'crate' && q.y > p[1] + .3 && q.y < p[1] + 1.6 && f > 0 && f < q.hz + 1.4 && abs(a * fz - b * fx) < q.hx + .3; });
    if ((hold -= dt) <= 0 && ground && (sim.car ? pilot.waiting : !on(p[0] + fx * 1.1, p[2] + fz * 1.1) || crate || pilot.waiting || sim.blocked || sim.ladder)) hold = .1 + .4 * random();
    if ((whim -= dt) <= 0) { whim = .5 + 2 * random(); off = (random() - .5) * 2.4; if (random() < .12) hold = .3; if (random() < .06) stop = .5; }
    stop -= dt;
    // aside to where the way goes round something
    let want = off;
    for (const q of L.route) if (q.around && hypot(q[0] - p[0], q[2] - p[2]) < 4.5) want = (q[0] - p[0]) * -fz + (q[2] - p[2]) * fx + (pilot.side?.off || 0);
    // over to a small roof beside the way, where the golden pomegranate is
    const beside = how === 'stick' && ground && near.find((q) => { const a = q.x - p[0], b = q.z - p[2], f = a * fx + b * fz; return q.side && f > 1 && f < 6 && hypot(a, b) < 11; });
    if (beside) { want = ((beside.x - p[0]) * -fz + (beside.z - p[2]) * fx) * 3; if (abs(pilot.lane) > pilot.room - .15 && hold <= 0) hold = .4; }
    const o = {jump: hold > 0, press: sim.st === 'air' && v[1] < -2 && random() < .02, dive: how === 'swipe' && sim.st === 'air' && random() < .004};
    if (how === 'swipe') { const to = abs(want) < 1 ? 0 : sign(want) * 2.1; if (abs(to - pilot.lane) > .3 && random() < .3) o.step = sign(to - pilot.lane); o.brake = stop > 0; }
    else if (how === 'tilt') Object.assign(o, {side: max(-1, min(1, want / 2.6)), ahead: stop > 0 ? 0 : 1, place: true});
    else Object.assign(o, {side: max(-1, min(1, (want - pilot.lane) * 1.5)), ahead: stop > 0 ? -.6 : random() < .001 ? .4 : 1});
    for (const k of ['side', 'ahead']) if (k in o) o[k] = Math.round(o[k] * 100) / 100;
    return o;
  };
}

// one step of the game, as main.js puts it together
function drive(sim, pilot, o, dt) {
  if (o.step) pilot.step(o.step);
  const push = 'side' in o ? {side: o.side, ahead: o.ahead, place: Boolean(o.place)} : null, way = pilot.steer(dt, Boolean(o.brake), push), inp = {auto: true, hand: Boolean(push), ...way, jump: o.jump, press: Boolean(o.press), dive: Boolean(o.dive)};
  sim.step(dt, inp);
  return inp;
}

// the collecting, copied from play() in main.js without what is seen and heard: a change there has to be made here too
function tally(sim) {
  const L = sim.L, W = {hearts: 3, flow: 0, fl: 0, poms: 0, lit: 0, kmask: 0, secret: 0, home: 0}, {hypot, abs, min, floor} = Math;
  const worth = () => W.flow >= 25 ? 3 : W.flow >= 10 ? 2 : 1, flow = (n) => { W.flow += n; W.fl = 2.6; };
  return (dt, inp, fast) => {
    const p = sim.p;
    if (fast > 5 && inp.x * inp.x + inp.z * inp.z > .5 && hypot(sim.v[0], sim.v[2]) < 2.5) W.flow = 0;
    for (const e of sim.events) {
      if (e.t === 'land') { if (W.leap && sim.on?.kind !== 'crate') { flow(2); W.poms += worth(); } W.leap = null; }
      if (e.t === 'fling') { const a = L.items.filter((o) => o.l === e.l); if (a.length && !e.l.full && a.every((o) => o.got)) { e.l.full = 1; W.poms += 10; } }
      if (e.t === 'bounce') flow(2);
      if (e.t === 'fall' || e.t === 'splash') { W.flow = 0; W.leap = null; W.hearts--; }
    }
    for (const o of L.items) {
      if (o.got) continue;
      if (o.t === 'pom' && !o.l) { const a = p[0] - o.x, b = p[1] + .5 - o.y, c = p[2] - o.z, d = hypot(a, b, c); if (d < 2.1 && d > .01) { const k = min(1, dt * (14 - d * 4) / d); o.x += a * k; o.y += b * k; o.z += c * k; } }
      const dx = o.x - p[0], dz = o.z - p[2], dy = o.y - p[1] - (o.t === 'kit' ? 0 : .3);
      if (dx * dx + dz * dz > o.r * o.r || abs(dy) > (o.t === 'lamp' ? 2.6 : 1.9)) continue;
      o.got = true;
      if (o.t === 'pom') { flow(1); const was = W.poms; W.poms += worth(); if (floor(W.poms / 40) > floor(was / 40) && W.hearts < 3) W.hearts++; }
      if (o.t === 'lamp') { W.lit++; flow(2); }
      if (o.t === 'kit') { flow(3); W.kmask |= 1 << o.i; }
      if (o.t === 'secret') W.secret = 1;
    }
    if (sim.st === 'air') for (const q of L.plats) if (q.kind === 'crate' && !q.leapt && p[1] > q.y - .05 && p[1] < q.y + 1.7) { const [lx, lz] = sim.local(q); if (abs(lx) < q.hx && abs(lz) < q.hz) { q.leapt = 1; W.leap = q; } }
    if (sim.st !== 'carry' && sim.st !== 'line' && !sim.car?.train.solo) W.fl -= dt;
    if (W.fl <= 0) W.flow = 0;
    if (sim.on === L.goal && sim.st === 'ground' && sim.local(L.goal)[1] < L.goal.hz - 2.6) W.home = 1;
    return [W.poms, W.flow, W.hearts, W.lit, W.kmask, W.secret, W.home];
  };
}

(async () => {
  const R = await rules(), EVERY = 6, HOW = ['stick', 'swipe', 'tilt'];
  for (const n of only.length ? only : [...Array(12).keys()]) for (const [k, how] of HOW.entries()) {
    const c = JSON.parse(fs.readFileSync(path.join(here, `../Data/Courses/${n}.json`))), L = level(c, R), sim = new R.Sim(L), pilot = new R.Pilot(sim), play = player(sim, pilot, how, 7 + n * 10 + k), count = tally(sim);
    const presses = [], places = [], events = [], score = [];
    let last = '', sum = '', done = 0, t = 0;
    for (; t < 60 * 300 && done < 60; t++) {
      const o = play(), key = JSON.stringify([o.jump ? 1 : 0, o.press ? 1 : 0, o.dive ? 1 : 0, o.brake ? 1 : 0, o.step || 0, ...'side' in o ? [o.side, o.ahead] : []]);
      if (key !== last) { presses.push([t, ...JSON.parse(key)]); last = key; }
      const fast = sim.st === 'ground' ? Math.hypot(sim.v[0], sim.v[2]) : 0, now = count(1 / 60, drive(sim, pilot, o, 1 / 60), fast);
      if (String(now) !== sum) { score.push([t, ...now]); sum = String(now); }
      for (const e of sim.events) events.push([t, e.t]);
      if (sim.events.some((e) => e.t === 'set')) pilot.restart();
      sim.events.length = 0;
      if (t % EVERY === 0) places.push(...sim.p.map((v) => +v.toFixed(4)));
      if (sim.on === L.goal) done++;
    }
    fs.writeFileSync(path.join(here, `linux/runs/${n}-${how}.json`), JSON.stringify({course: n, how, steps: t, every: EVERY, presses, places, events, score}));
    console.log(n, c.name, how, done ? 'home' : `stopped at ${sim.s | 0} of ${c.long | 0} m`, (t / 60 | 0) + ' s, pomegranates, streak, hearts, lanterns, kittens, golden, home:', sum);
  }
})();
