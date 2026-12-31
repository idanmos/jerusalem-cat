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
  // An old quarter has no paths on the map, only what is open between its houses: a net of squares, and the shortest ways through it from place to place along the course
  const alleys = [];
  if (!(l.paths || []).length && !rails.length) {
    const C = 1.25, key = (i, j) => i + ',' + j, known = new Map, boxes = (l.b || []).map(({p}) => [Math.min(...p.map((q) => q[0])), Math.max(...p.map((q) => q[0])), Math.min(...p.map((q) => q[1])), Math.max(...p.map((q) => q[1])), p]);
    const house = (x, z) => boxes.some(([a, b, c, d, p]) => { if (x < a || x > b || z < c || z > d) return false; let inside = false; for (let i = 0, j = p.length - 1; i < p.length; j = i++) if ((p[i][1] > z) !== (p[j][1] > z) && x < (p[j][0] - p[i][0]) * (z - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]) inside = !inside; return inside; });
    const plat = (x, z) => L.plats.some((q) => { const a = x - q.x, b = z - q.z; if (a * a + b * b > (q.hx + q.hz + 1) ** 2) return false; const c = cos(q.yaw), s = sin(q.yaw); return Math.abs(a * c - b * s) < q.hx + 0.5 && Math.abs(a * s + b * c) < q.hz + 0.5; });
    const open = (i, j) => { const k = key(i, j); let v = known.get(k); if (v === undefined) { const x = i * C, z = j * C; v = near(x, z) && L.ground.water(x, z) === null && ![[0, 0], [0.7, 0], [-0.7, 0], [0, 0.7], [0, -0.7]].some(([a, b]) => house(x + a, z + b) || plat(x + a, z + b)); known.set(k, v); } return v; };
    const stops = []; // on both sides of the way, every 24 metres
    for (let i = 0, far = 99; i + 1 < L.route.length; i++) {
      const [a, b] = [L.route[i], L.route[i + 1]], d = hypot(b[0] - a[0], b[2] - a[2]) || 1; far += d; if (far < 24) continue; far = 0;
      for (const side of [-1, 1]) { let best = null; for (let r = 5; r < 26 && !best; r += 1.5) for (const w of [0, 4, -4]) { const x = a[0] - (b[2] - a[2]) / d * side * r + (b[0] - a[0]) / d * w, z = a[2] + (b[0] - a[0]) / d * side * r + (b[2] - a[2]) / d * w, q = [round(x / C), round(z / C)]; if (open(...q)) { best = q; break; } } if (best) stops.push(best); }
    }
    const way = (from, to) => { // rings of equal length; a step across a corner is longer
      const back = new Map([[key(...from), null]]); let edge = [from];
      for (let n = 0; n < 90 && edge.length; n++) { const next = []; for (const q of edge) for (const [a, b] of [[1, 0], [0, 1], [-1, 0], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1]]) { const t = [q[0] + a, q[1] + b], k = key(...t); if (back.has(k) || !open(...t) || a && b && !(open(q[0] + a, q[1]) && open(q[0], q[1] + b))) continue; back.set(k, q); next.push(t); } if (back.has(key(...to))) break; edge = next; }
      if (!back.has(key(...to))) return null;
      const line = []; for (let q = to; q; q = back.get(key(...q))) line.push([q[0] * C, q[1] * C]);
      for (let n = 0; n < 3; n++) for (let i = 1; i + 1 < line.length; i++) line[i] = [0, 1].map((k) => (line[i - 1][k] + 2 * line[i][k] + line[i + 1][k]) / 4);
      return line;
    };
    const even = (w) => { const out = [w[0]]; let left = 2; for (let i = 1; i < w.length; i++) { let [x, z] = w[i - 1], d = hypot(w[i][0] - x, w[i][1] - z); while (d >= left) { x += (w[i][0] - x) * left / d; z += (w[i][1] - z) * left / d; d -= left; left = 2; out.push([x, z]); } left -= d; } return out; }; // a point every two metres
    stops.forEach((q, i) => { for (const o of [1, 2, 3]) if (stops[i + o]) { const w = way(q, stops[i + o]); if (w && w.length > 10) alleys.push(even(w)); } });
  }
  for (const path of [...l.paths || [], ...beside, ...alleys]) {
    let line = [];
    const cut = () => { if (line.length >= 8) lines.push(line.flat()); line = []; };
    if (alleys.includes(path)) { line = path.map(([x, z]) => [x, L.ground.at(x, z), z].map((v) => round(v * 100))); cut(); continue; }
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
