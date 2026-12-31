// walks.js : the ways on foot beside every course, as they are on the map: Courses/<number>walks.json, lines of [x, y, z, x, y, z …] in centimetres.
//   NODE_PATH=tools/bench:node_modules node ios/tools/walks.js <folder> [numbers…]
const {chromium} = require('playwright'), fs = require('fs');
const [out = 'ios/Data/Courses', ...only] = process.argv.slice(2);

async function gather(n) {
  const {CITY} = await import('./city.js'), {W, LEVELS} = window.__native, L = W.L, l = CITY.lv[LEVELS[n].of ?? n], {hypot, ceil, round, cos, sin} = Math;
  const free = (x, z) => L.ground.water(x, z) === null && !L.plats.some((q) => { const a = x - q.x, b = z - q.z, c = cos(q.yaw), s = sin(q.yaw); return Math.abs(a * c - b * s) < q.hx + 0.9 && Math.abs(a * s + b * c) < q.hz + 0.9; })
    && !(l.b || []).some(({p}) => { let inside = false; for (let i = 0, j = p.length - 1; i < p.length; j = i++) if ((p[i][1] > z) !== (p[j][1] > z) && x < (p[j][0] - p[i][0]) * (z - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]) inside = !inside; return inside; });
  const near = (x, z) => L.route.some((q) => hypot(q[0] - x, q[2] - z) < 42), lines = [];
  // where the light rail runs the street belongs to walkers: along both sides of the rails, near the houses and further out
  const rails = [...new Set((L.trains || []).map((t) => t.track))].map((t) => t.p.map(([x, , z]) => [x, z])), clear = (x, z) => rails.every((r) => r.every((q) => hypot(q[0] - x, q[1] - z) > 2.9));
  const beside = rails.flatMap((r) => [-7.5, -4.2, 4.2, 7.5].map((o) => r.filter((q, i) => i % 4 === 0 && r[i + 4]).map((q, i) => { const b = r[i * 4 + 4], d = hypot(b[0] - q[0], b[1] - q[1]) || 1; return [q[0] - (b[1] - q[1]) / d * o, q[1] + (b[0] - q[0]) / d * o]; })));
  for (const path of [...l.paths || [], ...beside]) {
    let line = [];
    const cut = () => { if (line.length >= 8) lines.push(line.flat()); line = []; };
    for (let i = 1; i < path.length; i++) {
      const [a, b] = [path[i - 1], path[i]], d = hypot(b[0] - a[0], b[1] - a[1]), k = ceil(d / 2);
      for (let j = i > 1 ? 1 : 0; j <= k; j++) { const x = a[0] + (b[0] - a[0]) * j / k, z = a[1] + (b[1] - a[1]) * j / k; near(x, z) && free(x, z) && clear(x, z) ? line.push([x, L.ground.at(x, z), z].map((v) => round(v * 100))) : cut(); }
    }
    cut();
  }
  return {lines, keys: Object.keys(l).map((k) => k + ':' + (l[k]?.length ?? typeof l[k])).join(' ')};
}

(async () => {
  const b = await chromium.launch(), p = await b.newPage({viewport: {width: 64, height: 64}});
  p.on('pageerror', (e) => console.log('ERR', e.stack || e));
  await p.addInitScript(() => { window.__stay = window.__hold = window.__nodraw = 1; localStorage.setItem('goldroofs.1', JSON.stringify({v: 3, ctl: 2, done: {0: {t: 9, k: 0}}, taught: 2, mute: true, pace: 2, level: 0})); });
  await p.goto('http://localhost:8123/'); await p.waitForFunction('window.__ready');
  await p.evaluate(require('./winding.js'));
  const count = await p.evaluate(async () => { const {LEVELS} = await import('./world.js'); window.__native = {LEVELS, get W() { return __game.W; }}; return LEVELS.length; });
  for (const n of only.length ? only.map(Number) : [...Array(count).keys()]) {
    if (await p.evaluate((n) => __native.LEVELS[n].roam, n)) continue;
    await p.evaluate((n) => { __game.begin(n); }, n);
    await p.waitForFunction((n) => __game.state === 'play' && __game.lev === n, n, {timeout: 90000});
    const {lines, keys} = await p.evaluate(gather, n), metres = lines.reduce((s, q) => s + q.length / 3 * 2, 0);
    console.log(n, lines.length, 'ways,', metres, 'm |', keys);
    if (lines.length) fs.writeFileSync(`${out}/${n}walks.json`, JSON.stringify(lines));
  }
  await b.close();
})();
