// course.js : opens every place of the web game on the bench and writes the rules of its course, one file a place: Courses/<number>.json
// What the cat runs on, the way, the lines, the trains, what there is to collect, the roofs beside the way and the ground. No shapes to draw.
// All lengths are metres in the web game's own frame.
//   NODE_PATH=tools/bench:node_modules node ios/tools/course.js <folder> [numbers…]
const {chromium} = require('playwright'), fs = require('fs'), path = require('path');
const [out = 'ios/Data/Courses', ...only] = process.argv.slice(2);

function gather(n) {
  const {W, LEVELS} = window.__native, L = W.L, l = LEVELS[n], {hypot, floor, round} = Math;
  const r3 = (v) => round(v * 1000) / 1000, r2 = (v) => round(v * 100) / 100, spot = (o) => [o.x, o.y, o.z].map(r3);
  const trains = L.trains || [], tracks = [...new Set(trains.map((t) => t.track))], aboard = new Map();
  trains.forEach((t, i) => t.load.forEach(([car, o]) => aboard.set(o, [i, t.cars.indexOf(car)])));
  const plats = L.plats.filter((q) => q.kind !== 'car'), index = new Map(plats.map((q, i) => [q, i]));
  const plat = (q) => {
    const o = {kind: q.kind, at: spot(q), yaw: r3(q.yaw), half: [r3(q.hx), r3(q.hz)], bottom: r3(q.b)};
    if (q.slope) o.slope = +q.slope.toFixed(5);
    if (q.peak != null) o.peak = r3(q.peak);
    if (q.dip) o.dip = q.dip;
    if (q.r) o.radius = q.r;
    if (q.stop != null) o.stop = q.stop;
    for (const k of ['guard', 'thin', 'climb', 'side']) if (q[k]) o[k] = true;
    if (aboard.has(q)) o.on = aboard.get(q);
    return o;
  };
  const item = (o) => { const q = {kind: o.t, at: spot(o), reach: o.r}; if (o.l) q.line = L.lines.indexOf(o.l); if (aboard.has(o)) q.on = aboard.get(o); return q; };
  const zone = (f) => ({kind: f.t, at: spot(f), ...f.yaw && {yaw: r3(f.yaw)}, ...f.hx && {half: [f.hx, f.hz]}, ...f.r && {radius: f.r}, ...f.h && f.t === 'wind' && {high: f.h}});
  // the ground in squares of 32 metres near the way, a height every 2 metres, in centimetres; `water` where there is some
  const SIDE = 32, STEP = 2, M = SIDE / STEP + 1, squares = new Map;
  for (const [x, , z] of L.route) for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) { const a = floor(x / SIDE) + i, b = floor(z / SIDE) + j; squares.set(a + ',' + b, [a, b]); }
  const ground = [...squares.values()].map(([a, b]) => {
    const h = [], w = [];
    for (let j = 0; j < M; j++) for (let i = 0; i < M; i++) { const x = a * SIDE + i * STEP, z = b * SIDE + j * STEP, y = L.ground.water(x, z); h.push(round(L.ground.at(x, z) * 100)); w.push(y === null ? null : round(y * 100)); }
    return {x: a * SIDE, z: b * SIDE, h, ...w.some((y) => y !== null) && {w}};
  });
  const near = (x, z, r) => L.route.some((p) => hypot(p[0] - x, p[2] - z) < r);
  return {
    name: l.name, hint: l.toy, find: l.item[0], hard: l.hard, night: Boolean(l.night), glide: l.glide || 1.05, open: Boolean(l.skin || l.street), street: Boolean(l.street), bell: l.bell,
    long: r2(L.S.at(-1)), goal: index.get(L.goal), plats: plats.map(plat),
    way: L.route.map((p) => [...p.slice(0, 3).map(r3), p.around ? 1 : 0]), course: L.course.map(({p}) => p.flat().map(r3)),
    lines: L.lines.map((q) => ({a: q.a.map(r3), b: q.b.map(r3), sag: q.sag})),
    tracks: tracks.map((t) => t.p.map((q) => q.map(r2)).flat()),
    trains: trains.map((t) => ({track: tracks.indexOf(t.track), rear: t.rear, cars: t.cars.length, long: t.long, travel: r3(t.travel), top: t.top, pull: t.pull})),
    items: L.items.map(item), zones: L.fx.filter((f) => ['carpet', 'ring', 'jar', 'solid', 'wind', 'home'].includes(f.t)).map(zone),
    roofs: (L.realRoofs || []).filter((o) => near(o.cx, o.cz, o.r + 14)).map((o) => ({y: r2(o.y), p: o.p.flat().map(r2)})), ground,
  };
}

(async () => {
  fs.mkdirSync(out, {recursive: true});
  const b = await chromium.launch(), p = await b.newPage({viewport: {width: 64, height: 64}});
  p.on('pageerror', (e) => console.log('ERR', e.stack || e));
  await p.addInitScript(() => { window.__stay = window.__hold = window.__nodraw = 1; localStorage.setItem('goldroofs.1', JSON.stringify({v: 3, ctl: 2, done: {0: {t: 9, k: 0}}, taught: 2, mute: true, pace: 2, level: 0})); });
  await p.goto('http://localhost:8123/'); await p.waitForFunction('window.__ready');
  await p.evaluate(require('./winding.js'));
  const count = await p.evaluate(async () => { const {LEVELS} = await import('./world.js'); window.__native = {LEVELS, get W() { return __game.W; }}; return LEVELS.length; });
  for (const n of only.length ? only.map(Number) : [...Array(count).keys()]) {
    if (await p.evaluate((n) => __native.LEVELS[n].roam, n)) continue; // the free roaming has an exporter of its own
    await p.evaluate((n) => { __game.begin(n); }, n);
    await p.waitForFunction((n) => __game.state === 'play' && __game.lev === n, n, {timeout: 90000});
    const c = await p.evaluate(gather, n), text = JSON.stringify(c);
    fs.writeFileSync(path.join(out, n + '.json'), text);
    console.log(n, c.name, c.long + ' m,', c.plats.length, 'pieces,', c.items.length, 'items,', c.lines.length, 'lines,', c.trains.length, 'trains,', c.roofs.length, 'roofs,', c.ground.length, 'squares,', (text.length / 1024 | 0) + ' KB');
  }
  await b.close();
})();
