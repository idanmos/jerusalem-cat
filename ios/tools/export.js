// export.js : opens a place of the web game on the bench (see "Making the data" in ios/README.md) and writes it as raw triangles: raw.bin + raw.json,
// and what moves or can be touched there, each around its own zero: things.bin + life.json.
// The houses close by get real windows, doors and sills here; in the web game those are painted by a shader.
//   NODE_PATH=tools/bench:node_modules node ios/tools/export.js <folder> [number of the course; without it, the free roaming in Nahlaot]
//   ALONE=1 leaves the market out of the free roaming: Nahlaot by itself, as it is in the app today
//   PORT=<port> serves the web game on another port than 8123, when several places are made side by side
const {chromium} = require('playwright'), fs = require('fs'), path = require('path');
const out = process.argv[2] || 'ios/build', COURSE = process.argv[3] ? +process.argv[3] : null;

async function gather({cx, cz, path, bounds, market}) {
  const T = await import('./three.js'), {M} = await import('./gfx.js'), {lighter} = await import('./scatter.js'), {inside, polyIn} = await import('./city.js');
  const W = __game.W, L = W.L, G = L.ground, {hypot, max, min, floor, round, abs, PI, sin, cos} = Math;
  const lerp = (a, b, t) => a + (b - a) * t, course = !L.streets;
  // How far from the way each thing is still taken. The way is the course, or the middle of the place where the cat roams freely.
  // `bounds`: the free roaming with the market in it, one rectangle of the real city. `market`: where its shops stand, {box, lanes: [[name, [[x, z], ...]], ...]}
  const {NEAR, FINE, MID, FULL, LIGHT, SMALL, WOODS, TOWN, FAR} = course ? {NEAR: 11, FINE: 6, MID: 110, FULL: 7, LIGHT: 45, SMALL: 45, WOODS: 110, TOWN: 260, FAR: 1500} : {NEAR: 54, FINE: 40, MID: 200, FULL: 24, LIGHT: 60, SMALL: 70, WOODS: 150, TOWN: 400, FAR: 1500};
  const laneAt = ([x, , z]) => { // the street a wall looks on
    const [x0, x1, z0, z1] = market.box; if (x < x0 || x > x1 || z < z0 || z > z1) return null;
    let best = null, far = 4.6;
    for (const [name, line] of market.lanes) for (let i = 1; i < line.length; i++) { const d = lineFar(line[i - 1], line[i], x, z); if (d < far) { far = d; best = name; } }
    return best;
  };
  const lineFar = (p, q, x, z) => { const a = q[0] - p[0], b = q[1] - p[1], k = max(0, min(1, ((x - p[0]) * a + (z - p[1]) * b) / (a * a + b * b || 1))); return hypot(p[0] + a * k - x, p[1] + b * k - z); };
  const noTree = (x, y, z) => { const lane = market && laneAt([x, y, z]); return lane && !['אגריפס', 'יפו', 'הקו האדום'].includes(lane); }; // the city's own map spreads trees between the houses; in the market's lanes there is no room for one
  const way = [];
  if (path) for (let i = 1; i < path.length; i++) { const [a, b] = [path[i - 1], path[i]], n = Math.ceil(hypot(b[0] - a[0], b[1] - a[1]) / 4); for (let k = 0; k < n; k++) way.push([lerp(a[0], b[0], k / n), lerp(a[1], b[1], k / n)]); }
  else if (course) for (let i = 1; i < L.route.length; i++) { const [a, b] = [L.route[i - 1], L.route[i]], n = Math.ceil(hypot(b[0] - a[0], b[2] - a[2]) / 4); for (let k = 0; k < n; k++) way.push([lerp(a[0], b[0], k / n), lerp(a[2], b[2], k / n), lerp(a[1], b[1], k / n)]); }
  else way.push([cx, cz]);
  const off = (x, z, y = 1e9) => { let d = 1e9; for (const p of way) { const e = (p[0] - x) ** 2 + (p[1] - z) ** 2 + max(0, (p[2] ?? -1e9) - y - 1) ** 2 * 4; if (e < d) d = e; } return Math.sqrt(d); }; // what lies deep under the way counts as further off
  const IDS = ['wall', 'facade', 'roof', 'tiles', 'ashlar', 'plaster', 'leaf', 'plain', 'prop', 'ground', 'hill', 'glass', 'metal', 'wood', 'bark', 'grass', ...course ? ['cloth', 'sign', 'water'] : []];
  const soup = Object.fromEntries(IDS.map((k) => [k, []])); // 14 numbers a point: place, normal, uv, colour, extra
  const names = new Map(Object.entries(M).map(([k, v]) => [v, k]));
  const kindOf = (m) => {
    m = m.twin ? Object.getPrototypeOf(m) : m;
    if (course && (m === W.water?.water.mat || m.color?.getHex() === 0x24403c && !m.vertexColors)) return 'water'; // the lakes, and the brooks
    const n = names.get(m);
    if (course && n === 'win') return 'glass';
    if (n) return {block: 'ashlar', ashlar: 'ashlar', flag: 'ashlar', rock: 'ashlar', plaster: 'plaster', leaf: 'leaf', plain: 'plain', paint: 'plain', clay: 'plain', linen: 'plain', fruit2: 'plain', wood: 'wood', bronze: 'metal', rail: 'metal', gold: 'metal', prop: 'prop', bark: 'bark', ground: 'ground', hill: 'hill'}[n];
    const key = (m.customProgramCacheKey?.() || '').replace(/dark$/, ''), pic = (m.map?.image?.src || '').split('/').pop();
    return key === 'facade' ? 'facade' : key === 'ground' ? 'ground' : pic === 'roof.webp' ? 'roof' : pic === 'rtile.webp' ? 'tiles' : key === 'plain0' ? 'plain' : course && key === 'cloth1' ? 'cloth' : null;
  };
  // A course keeps no list of its houses, so they are read back from their painted walls: six points a wall, each wall going on where the last one ended
  const housesOf = (root) => {
    const all = [];
    root.traverse((o) => {
      if (!o.isMesh || kindOf(o.material) !== 'facade') return;
      const {position: P, wa: A} = o.geometry.attributes, at = (i) => [P.getX(i), P.getZ(i)], same = (p, q) => hypot(p[0] - q[0], p[1] - q[1]) < 1e-3;
      let h = null;
      for (let i = 0; i < P.count; i += 6) {
        const q = [...Array(6).keys()].map((k) => i + k), y = q.map((k) => P.getY(k)), low = min(...y), high = max(...y);
        if (A.getX(i) < .11) { if (h) h.para = high - low - .02; continue; } // the inner side of the rim of the roof
        const ends = q.filter((k) => P.getY(k) < low + .01).map(at), a = ends[0], b = ends.find((p) => !same(p, a)), last = h?.p.at(-1);
        if (!b) continue;
        const next = last && abs(h.top - high) < 1e-3 && (same(last, a) ? b : same(last, b) ? a : null);
        if (next) h.p.push(next); else all.push(h = {p: [b, a], top: high, lo: low + 1, para: 0, first: [a, b]});
      }
    });
    return all.map((h) => {
      const p = h.p.slice(0, -1), c = [0, 1].map((k) => p.reduce((s, q) => s + q[k], 0) / p.length); // the last corner is the first again
      return {p, y: h.top - h.para, lo: h.lo, para: h.para, cx: c[0], cz: c[1], r: max(...p.map((q) => hypot(q[0] - c[0], q[1] - c[1])))};
    }).filter((h) => h.p.length > 2);
  };
  // A pond beside the way lies as low as the map has it, but the land there was raised to the way: in the browser it is a pit. Here it is raised with the land.
  const raised = [];
  for (const w of course ? G.waters : []) { const h = w.p.map((q) => G.land(...q)).sort((a, b) => a - b), y = h[floor(h.length * .3)]; if (y - w.y > 1.2) { raised.push({...w, was: w.y, now: y}); w.y = y; } }
  const lifted = (x, z, y, kind) => {
    const w = raised.find((w) => x > w.x0 && x < w.x1 && z > w.z0 && z < w.z1 && (inside(w.p, x, z) || polyIn(w.p, x, z) < 13));
    if (!w) return y;
    if (kind === 'water') return abs(y - w.was) < .02 ? w.now : G.at(x, z) + .07;
    const d = inside(w.p, x, z) ? 0 : polyIn(w.p, x, z), bank = d < .15 && kind !== 'grass' ? w.now - .08 : max(G.at(x, z) - .05, w.now + .05 - max(0, d - 1.5) * .3); // where the land falls away, a low dam holds the water
    return bank;
  };
  let lush = 0; W.g.traverse((o) => { if (o.material?.uf?.gw) lush = o.material.uf.gw.value; });
  const near = (L.houses || housesOf(W.g)).filter((h) => off(h.cx, h.cz) - h.r < NEAR);
  const ofNear = (x, z) => near.some((h) => hypot(h.cx - x, h.cz - z) < h.r + 1 && polyIn(h.p, x, z) < .06);
  const v = new T.Vector3, n = new T.Vector3, N3 = new T.Matrix3, I = new T.Matrix4;
  // copies a geometry, triangle by triangle
  const [gx, gz, gw] = L.D.ground;
  const add = (kind, g, m, {tint = [1, 1, 1], far = 1e9, skip, tile, hangs, shine = 0} = {}) => {
    const {position: P, normal: N, uv: U, color: C, wa: A} = g.attributes, ix = g.index?.array, count = ix ? ix.length : P.count, q = soup[kind];
    N3.getNormalMatrix(m);
    for (let i = 0; i < count; i += 3) {
      const t = [];
      for (let k = 0; k < 3; k++) {
        const j = ix ? ix[i + k] : i + k;
        v.fromBufferAttribute(P, j).applyMatrix4(m); n.fromBufferAttribute(N, j).applyMatrix3(N3).normalize();
        if (raised.length && (kind === 'ground' || kind === 'water')) { const y = lifted(v.x, v.z, v.y, kind); if (y !== v.y) { v.y = y; if (kind === 'ground') n.set(G.at(v.x - 2, v.z) - G.at(v.x + 2, v.z), 4, G.at(v.x, v.z - 2) - G.at(v.x, v.z + 2)).normalize(); } }
        let a = U ? U.getX(j) : 0, b = U ? U.getY(j) : 0;
        if (kind === 'leaf') { if (a >= 8) a -= 8; else b /= 2; } // the twigs of trees.py are the upper half of the sheet, the bushes of the web game the lower
        const loose = hangs ? b : 0; // how far a point of a cloth is from where it hangs
        if (tile !== undefined) { a = (tile % 4 + .01 + .98 * a) / 4; b = (floor(tile / 4) + .99 - .98 * b) / 8; } // its own picture is one of 4 by 8 on one sheet
        if (course && kind === 'ground') { a = (v.x - gx) / gw; b = 1 - (v.z - gz) / gw; } // its place on the painted map
        const green = course && kind === 'ground' ? lush : loose; // how green it is, 0 to 1, or -1: only the gardens on the map are
        t.push([v.x, v.y, v.z, n.x, n.y, n.z, a, b, (C ? C.getX(j) : 1) * tint[0], (C ? C.getY(j) : 1) * tint[1], (C ? C.getZ(j) : 1) * tint[2], A ? A.getX(j) : 0, A ? A.getY(j) : shine || green, A ? A.getZ(j) : 0]);
      }
      if (course && (kind === 'plaster' || kind === 'ashlar')) for (const p of t) { const l = p[8] * .3 + p[9] * .59 + p[10] * .11; (kind === 'plaster' ? [1.02, 1.1, 1.26] : [1.08, 1.01, .9]).forEach((k, i) => { p[8 + i] = min(1, lerp(p[8 + i], l * k * 1.12, kind === 'plaster' ? .85 : .5)); }); } // the warm light is here already, so the stone itself is paler than in the web game
      const x = (t[0][0] + t[1][0] + t[2][0]) / 3, z = (t[0][2] + t[1][2] + t[2][2]) / 3;
      if (off(x, z) > far || skip?.(x, z, t) || market && (kind === 'leaf' || kind === 'bark') && noTree(x, 0, z)) continue;
      for (const p of t) q.push(...p);
    }
  };

  const ropes = L.fx.filter((f) => f.t === 'line'), awnings = L.fx.filter((f) => f.t === 'awn'), cars = L.fx.filter((f) => f.t === 'car'), sheet = [];
  const tileOf = (m) => { const c = m.map.image, i = sheet.indexOf(c); return i < 0 ? sheet.push(c) - 1 : i; };
  const loose = new Set(course ? [...ropes.map((f) => f.b), ...awnings.map((f) => f.c.m), ...cars.map((f) => f.m), ...W.npc.all.map((n) => n.body.g)] : W.antics.spots.map((o) => o.m)); // what moves, or what the cat plays with, is no part of the place

  const cloths = W.cloths.map(([c]) => [c.m, L.fx.some((f) => f.c === c) ? 'lies' : 'hangs']);

  // ---- what the game has built
  for (const [root, far] of [[W.g, TOWN], [W.back, FAR]]) {
    root.updateMatrixWorld(true);
    root.traverse((o) => {
      if (!o.isMesh || o.isInstancedMesh || o.isSkinnedMesh || o.type !== 'Mesh') return;
      for (let q = o; q; q = q.parent) if (q.isBone || q.isSkinnedMesh || loose.has(q)) return;
      const kind = kindOf(o.material);
      if (course && o.geometry.type === 'PlaneGeometry' && o.material.map?.image?.toDataURL) { add('sign', o.geometry, o.matrixWorld, {tile: tileOf(o.material)}); return; }
      if (!kind || names.get(o.material) === 'gold' && root === W.g) return;
      if (kind === 'cloth') { const [, c] = cloths.find((q) => q[0] === o); add(kind, o.geometry, o.matrixWorld, {tile: tileOf(o.material), hangs: c === 'hangs'}); return; }
      if (bounds && kind === 'ground') return; // it gets one ground of its own, below
      const reach = kind === 'hill' ? 6000 : kind === 'ground' ? 700 : root === W.back && kind === 'metal' ? 4500 : far;
      const skip = kind === 'facade' && root === W.g ? (x, z, t) => t[0][12] > .6 && ofNear(x, z) : kind === 'ground' ? course ? null : (x, z) => max(abs(x - cx), abs(z - cz)) < 63 : null;
      add(kind, o.geometry, o.matrixWorld, {far: reach, skip});
    });
  }
  const S = L.scatter, at = new T.Matrix4, count = () => IDS.reduce((n, k) => n + soup[k].length / 42, 0), told = [['built', count()]], solid = []; // what an animal walks around
  for (const [name, k] of Object.entries(S.kinds)) {
    if (['pom', 'apple'].includes(name)) continue;
    const stone = course && /^r\d/.test(name); // field stones lie there by the thousand
    const light = k.parts.map(([g, m]) => [lighter(g, stone ? 4 : 10), m]), full = course ? k.parts.map(([g, m]) => [lighter(g, stone ? 6 : 30), m]) : k.parts; // the camera of a course is never close
    const wide = max(...k.parts.map(([g]) => { g.computeBoundingBox(); const b = g.boundingBox; return max(b.max.x - b.min.x, b.max.z - b.min.z) / 2; }));
    if (course) for (const e of k.at) { const R = min(1.2, wide * hypot(e[0], e[1], e[2])); if (R > .4) solid.push([e[12], e[14], R + .5]); }
    k.at.forEach((e, i) => {
      const d = off(e[12], e[14], e[13]), c = new T.Color(k.tints[i]);
      if (d > (k.plain ? WOODS + 20 : SMALL) || name === 'ac' && Math.abs(e[14]) < .5 && e[13] > 8) return; // in Mahane Yehuda the web game hangs twenty coolers in the sky
      for (const [g, m] of d < FULL ? full : d < LIGHT || !k.plain ? light : k.plain) { const mat = typeof m === 'string' ? M[m] : m; add(kindOf(mat), g, at.fromArray(e), {tint: [c.r, c.g, c.b]}); }
    });
  }
  if (course && W.evening) { // the bulbs of the evening, as small balls that shine by themselves
    const ball = new T.SphereGeometry(.075, 6, 4), m = new T.Matrix4, c = new T.Color;
    W.g.traverse((o) => { if (o.isInstancedMesh && o.geometry.parameters?.radius === .055) for (let i = 0; i < o.count; i++) { o.getMatrixAt(i, m); o.getColorAt(i, c); add('plain', ball, m, {tint: [c.r / 3.2, c.g / 3.2, c.b / 3.2], shine: 1}); } });
  }
  told.push(['small things', count()]);
  // A grove is trees by the hundred, and most of them are never close to the cat: the whole tree near the way,
  // a lighter copy further off, and the least of it at the edge. In Mount Scopus and the zoo the trees were
  // more than half of what the place weighed open (132 and 127 MB); this is what brings them down.
  // Leaves are cards: one that is pulled together is no leaf any more, so some of them go and the rest grow by as much.
  const thinned = (g, k) => {
    const I = g.index.array, P = g.attributes.position, n = I.length / 6; if (n % 1) return g;
    const soup = {}, names = Object.keys(g.attributes), index = []; for (const a of names) soup[a] = [];
    for (let q = 0, c = 0; q < n; q++) {
      const ids = [...new Set(I.subarray(q * 6, q * 6 + 6))]; if (ids.length !== 4) return g;
      if (Math.imul(q + 1, 2654435761) >>> 0 >= 4294967296 / k) continue;
      const mid = [0, 1, 2].map((e) => ids.reduce((t, v) => t + P.array[v * 3 + e], 0) / 4), grow = Math.sqrt(k) * .96;
      for (const v of ids) for (const a of names) { const A = g.attributes[a]; for (let e = 0; e < A.itemSize; e++) { const x = A.array[v * A.itemSize + e]; soup[a].push(a === 'position' ? mid[e] + (x - mid[e]) * grow : x); } }
      for (let t = 0; t < 6; t++) index.push(c + ids.indexOf(I[q * 6 + t])); c += 4;
    }
    const h = new T.BufferGeometry(); for (const a of names) h.setAttribute(a, new T.Float32BufferAttribute(soup[a], g.attributes[a].itemSize)); h.setIndex(index); return h;
  };
  const copies = new Map(), copyOf = (g, leaf, far) => { if (!g.index) return g; const k = (far ? 'far:' : 'mid:') + g.uuid; return copies.get(k) || copies.set(k, leaf ? thinned(g, far ? 3.5 : 1.8) : lighter(g, far ? 9 : 16)).get(k); };
  for (const o of S.groves) o.at.forEach((e, i) => {
    const d = off(e[12], e[14], e[13]);
    if (d > (o.colors ? WOODS - 30 : o.meshes.some((m) => kindOf(m.material) === 'leaf') ? MID : WOODS)) return;
    for (const m of o.meshes) add(kindOf(m.material), d < FULL ? m.geometry : copyOf(m.geometry, kindOf(m.material) === 'leaf', d >= LIGHT), at.fromArray(e), {tint: o.colors ? o.colors[i] : [1, 1, 1]});
  });

  told.push(['trees and cars', count()]);
  // ---- grass, reeds and anemones: every blade is one triangle, or two where it is tall, and knows how loose it hangs in the wind
  if (course && W.meadow) {
    const {rng} = await import('./world.js'), r = rng(5), col = (h) => new T.Color(h).toArray(), pick = (l) => l[floor(r() * l.length)];
    const GREEN = [0x93c04c, 0x7cad42, 0xa9c65c, 0xc6c574].map(col), REED = [0x8ea053, 0xa7ab62, 0x74903f, 0xb9ae72].map(col), RED = [0xc4161c, 0xd42a24, 0xb01226].map(col);
    const tri = (pts) => { for (const [p, c, l] of pts) soup.grass.push(...p, 0, 1, 0, 0, 0, ...c, 0, l, 0); };
    const plant = (kind, x, y, z, s) => {
      const d = off(x, z), reed = kind === 'reeds';
      if (d > (reed ? 90 : 26)) return;
      if (kind === 'anemone') {
        for (let i = 0; i < 3; i++) {
          const X = x + (r() - .5) * .5, Z = z + (r() - .5) * .5, h = .3 + r() * .2, c = pick(RED), top = [X, y + h, Z];
          tri([[[X - .012, y, Z], [.09, .16, .04], 0], [[X + .012, y, Z], [.09, .16, .04], 0], [top, [.12, .2, .05], h]]);
          for (let q = 0; q < 5; q++) { const a = q * PI * .4, e = a + 1.2; tri([[[X, y + h, Z], [.03, .01, .04], h], [[X + cos(a) * .09, y + h + .035, Z + sin(a) * .09], c, h], [[X + cos(e) * .09, y + h + .035, Z + sin(e) * .09], c, h]]); }
        }
        return;
      }
      const n = reed ? 9 : d < 6 ? 14 : d < 12 ? 7 : d < 18 ? 3 : 2, thick = reed ? .03 * s : d < 6 ? .010 + .004 * r() : d < 12 ? .016 : d < 18 ? .030 : .040, tall = (reed ? 2.1 : .33) * min(s, reed ? 9 : 1.4); // far off, fewer and wider blades: the same green for less
      for (let i = 0; i < n; i++) {
        const a = r() * 6.28, e = (reed ? r() : Math.sqrt(r())) * .4 * s, X = x + cos(a) * e, Z = z + sin(a) * e, h = tall * (.55 + r() * .45), t = r() * 6.28, wx = cos(t) * thick, wz = sin(t) * thick, lean = h * (.14 + r() * .32), c = pick(reed ? REED : GREEN).map((q) => q * (reed ? 1 : .62 + r() * .3)), root = c.map((q) => q * .5);
        const tip = [X + cos(a) * lean, y + h, Z + sin(a) * lean];
        if (!reed) { tri([[[X - wx, y, Z - wz], root, 0], [[X + wx, y, Z + wz], root, 0], [tip, c, h]]); continue; }
        const m = [X + cos(a) * lean * .35, y + h * .6, Z + sin(a) * lean * .35], A = [m[0] - wx * .8, m[1], m[2] - wz * .8], B = [m[0] + wx * .8, m[1], m[2] + wz * .8], half = c.map((q) => q * .9);
        tri([[[X - wx, y, Z - wz], root, 0], [[X + wx, y, Z + wz], root, 0], [B, half, h * .6]]); tri([[[X - wx, y, Z - wz], root, 0], [B, half, h * .6], [A, half, h * .6]]); tri([[A, half, h * .6], [B, half, h * .6], [tip, c, h]]);
        if (i < 2) for (let q = 0; q < 3; q++) { const f = q * 2.1, g = f + 2.1, R = .05, brown = [.11, .055, .025], p = [tip[0] + cos(f) * R, tip[1] - .3, tip[2] + sin(f) * R], o = [tip[0] + cos(g) * R, tip[1] - .3, tip[2] + sin(g) * R]; tri([[p, brown, h], [o, brown, h], [[tip[0], tip[1] + .06, tip[2]], brown, h]]); }
      }
    };
    for (const [kind, {list}] of Object.entries(W.meadow.patches)) for (const {at} of list) for (let k = 0; k < at.length; k += 16) plant(kind, at[k + 12], lifted(at[k + 12], at[k + 14], at[k + 13], 'grass'), at[k + 14], hypot(at[k], at[k + 1], at[k + 2]));
    // the banks of a brook are overgrown, with open places between
    const under = (x, z) => L.plats.some((q) => abs((x - q.x) * q.c - (z - q.z) * q.s) < q.hx + .3 && abs((x - q.x) * q.s + (z - q.z) * q.c) < q.hz + .3);
    for (const line of L.D.streams || []) line.forEach((a, i) => {
      const b = line[i + 1]; if (!b) return;
      const l = hypot(b[0] - a[0], b[1] - a[1]), nx = -(b[1] - a[1]) / l, nz = (b[0] - a[0]) / l;
      for (const side of [-1, 1]) for (let t = 0; t < l; t += .35 + r() * .7) {
        const o = side * (.9 + r() * r() * 1.7), x = lerp(a[0], b[0], t / l) + nx * o, z = lerp(a[1], b[1], t / l) + nz * o, full = sin((x + z) * .13) + .4 * sin((x - z) * .37);
        if (off(x, z) > 90 || under(x, z)) continue;
        if (full > -.1 && r() < .7 && off(x, z) > 3.2) plant('reeds', x, G.at(x, z) - .06, z, .35 + max(0, full) * .35 + r() * .2); else plant('grass', x, G.at(x, z) - .04, z, 1.1 + r() * .7);
      }
    });
    told.push(['grass', count()]);
  }
  // ---- the herds of the valley: where each grazes, and where it runs to. All of it is open: no water, no trunk, no rock, nothing of the way
  const herds = [], ponds = [];
  if (course && L.L.herds) {
    const {rng} = await import('./world.js'), r = rng(31);
    for (const o of S.groves) for (const e of o.at) solid.push([e[12], e[14], 1.6]);
    const cell = new Map(), key = (x, z) => floor(x / 8) + ',' + floor(z / 8);
    for (const q of solid) { const k = key(q[0], q[1]); cell.has(k) ? cell.get(k).push(q) : cell.set(k, [q]); }
    const brook = (x, z) => (L.D.streams || []).some((l) => l.some((b, i) => { if (!i) return false; const a = l[i - 1], n = hypot(b[0] - a[0], b[1] - a[1]) || 1, t = max(0, min(1, ((x - a[0]) * (b[0] - a[0]) + (z - a[1]) * (b[1] - a[1])) / n / n)); return hypot(lerp(a[0], b[0], t) - x, lerp(a[1], b[1], t) - z) < 3; }));
    const open = (x, z) => {
      for (let i = -1; i < 2; i++) for (let j = -1; j < 2; j++) if ((cell.get(key(x + i * 8, z + j * 8)) || []).some((q) => hypot(q[0] - x, q[1] - z) < q[2])) return false;
      return G.water(x, z) === null && !G.waters.some((w) => x > w.x0 - 3 && x < w.x1 + 3 && z > w.z0 - 3 && z < w.z1 + 3 && (inside(w.p, x, z) || polyIn(w.p, x, z) < 2)) && !brook(x, z)
        && !L.plats.some((q) => abs((x - q.x) * q.c - (z - q.z) * q.s) < q.hx + 1.4 && abs((x - q.x) * q.s + (z - q.z) * q.c) < q.hz + 1.4) && !near.some((h) => hypot(h.cx - x, h.cz - z) < h.r + 4);
    };
    const share = (x, z, R) => { let n = 0, all = 0; for (let i = -R; i <= R; i += 1.5) for (let j = -R; j <= R; j += 1.5) if (hypot(i, j) <= R) { all++; if (open(x + i, z + j)) n++; } return n / all; };
    const free = (a, b) => { const d = hypot(b[0] - a[0], b[1] - a[1]), nx = (b[1] - a[1]) / d, nz = (a[0] - b[0]) / d; let bad = 0, all = 0; for (let t = 0; t <= d; t += 1.5) for (const o of [-3, -1, 1, 3]) { all++; if (!open(lerp(a[0], b[0], t / d) + nx * o, lerp(a[1], b[1], t / d) + nz * o)) bad++; } return bad / all; };
    const spots = Array.from({length: 1500}, () => { const p = way[floor(r() * way.length)], a = r() * 2 * PI, d = 8 + r() * 26; return [p[0] + cos(a) * d, p[1] + sin(a) * d]; }).filter(([x, z]) => { const d = off(x, z); return d > 7 && d < 32 && share(x, z, 6) > .93; });
    const MOST = 5;
    for (let h = 0; h < MOST; h++) {
      const from = way[floor((h + .55) / MOST * way.length)], first = spots.filter(([x, z]) => hypot(x - from[0], z - from[1]) < 80 && !herds.flat().some((q) => hypot(q[0] - x, q[1] - z) < 30)).sort((a, b) => off(...a) - off(...b));
      let best = null;
      for (const a of first.slice(0, 60)) for (const b of spots) { const d = hypot(b[0] - a[0], b[1] - a[1]); if (d < 28 || d > 75) continue; const c = free(a, b); if (!best || c < best.c) best = {c, a, b}; if (c === 0) break; }
      if (best && best.c < .06) herds.push([best.a, best.b].map((q) => q.map((v) => +v.toFixed(1))));
    }
    // open water that a bird can swim to
    for (const w of G.waters) {
      const spots = [];
      for (let i = 0; i < 1200 && spots.length < 40; i++) {
        const x = w.x0 + r() * (w.x1 - w.x0), z = w.z0 + r() * (w.z1 - w.z0);
        if (off(x, z) < 45 && inside(w.p, x, z) && polyIn(w.p, x, z) > 1.1 && [-1, 0, 1].every((i) => [-1, 0, 1].every((j) => G.water(x + i, z + j) !== null)) && !L.plats.some((q) => abs((x - q.x) * q.c - (z - q.z) * q.s) < q.hx + .6 && abs((x - q.x) * q.s + (z - q.z) * q.c) < q.hz + .6) && !spots.some((q) => hypot(q[0] - x, q[1] - z) < 1.6)) spots.push([+x.toFixed(1), +z.toFixed(1)]);
      }
      if (spots.length > 3) ponds.push({y: +w.y.toFixed(2), spots});
    }
    // leaves of the white water lily lie on the small ponds; in winter few, and without flowers
    for (const w of G.waters.filter((w) => (w.x1 - w.x0) * (w.z1 - w.z0) < 900)) for (let i = 0, n = 0; i < 400 && n < 26; i++) {
      const x = w.x0 + r() * (w.x1 - w.x0), z = w.z0 + r() * (w.z1 - w.z0), d = polyIn(w.p, x, z); if (!inside(w.p, x, z) || d > 2.2 || d < .3 || off(x, z) > 60) continue;
      n++; const R = .07 + r() * .07, turn = r() * 6.28, c = new T.Color([0x3f5a26, 0x54692c, 0x6b5a2e][floor(r() * 3)]).toArray();
      for (let k = 0; k < 9; k++) for (const a of [[k, k + 1]]) { const p = (q) => [x + cos(turn + q * .66) * R, w.y + .012, z + sin(turn + q * .66) * R]; for (const q of [[x, w.y + .01, z], p(a[1]), p(a[0])]) soup.plain.push(...q, 0, 1, 0, 0, 0, ...c, 0, 0, 0); }
    }
    told.push(['ponds', ponds.length]);
    told.push(['meadows ' + spots.length + ', herds', herds.length]);
  }
  // ---- the ground close by, on a net of one metre; the cat walks on the same heights
  const n0 = 64, size = n0 * 2 + 1, heights = [];
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) heights.push(+G.at(cx - n0 + i, cz - n0 + j).toFixed(3));
  const H = (i, j) => heights[min(size - 1, max(0, j)) * size + min(size - 1, max(0, i))];
  const point = (i, j) => { const a = H(i - 1, j) - H(i + 1, j), b = H(i, j - 1) - H(i, j + 1), l = hypot(a, 2, b); return [cx - n0 + i, H(i, j), cz - n0 + j, a / l, 2 / l, b / l, 0, 0, 1, 1, 1, 0, 0, 0]; };
  if (!course && !bounds) for (let j = 0; j < size - 1; j++) for (let i = 0; i < size - 1; i++) { const [a, b, c, d] = [point(i, j), point(i, j + 1), point(i + 1, j + 1), point(i + 1, j)]; soup.ground.push(...a, ...b, ...c, ...a, ...c, ...d); }
  // with the market: one rectangle of ground over both neighbourhoods and the streets between, heights each metre
  // for the cat's feet, triangles each two metres for the eye. The painted map and the baked light of
  // Nahlaot keep their numbers; beyond them the shader falls back to plain sky light.
  let groundRect = null;
  if (bounds) {
    const [x0, x1, z0, z1] = [floor(bounds[0]) - 8, Math.ceil(bounds[1]) + 8, floor(bounds[2]) - 8, Math.ceil(bounds[3]) + 8], n = x1 - x0 + 1, m = z1 - z0 + 1, h = [];
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) h.push(+G.at(x0 + i, z0 + j).toFixed(3));
    groundRect = {x: x0, z: z0, n, m, h};
    const at = (i, j) => { const a = h[j * n + max(0, i - 1)] - h[j * n + min(n - 1, i + 1)], b = h[max(0, j - 1) * n + i] - h[min(m - 1, j + 1) * n + i], l = hypot(a, 2, b);
      return [x0 + i, h[j * n + i], z0 + j, a / l, 2 / l, b / l, 0, 0, 1, 1, 1, 0, 0, 0]; };
    for (let j = 0; j < m - 2; j += 2) for (let i = 0; i < n - 2; i += 2) { const [a, b, c, d] = [at(i, j), at(i, j + 2), at(i + 2, j + 2), at(i + 2, j)]; soup.ground.push(...a, ...b, ...c, ...a, ...c, ...d); }
  }

  // ---- walls with real openings
  const rnd = (s) => () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const PAINT = [[.12, .22, .27], [.10, .19, .15], [.25, .17, .10], [.33, .31, .27], [.09, .17, .24]], STONE = [[.93, .82, .64], [.87, .76, .55], [.96, .88, .74], [.83, .70, .48], [.90, .78, .61], [.78, .67, .47]];
  let windows = 0, doors = 0;
  const sills = [], stands = [], roll = {pots: 0, climbers: 0, boxes: 0, coolers: 0, gas: 0, benches: 0, laundry: 0, crates: 0, tiles: 0}; // what is put on the ground beside the walls: [x, y, z, radius, and its height if a cat can stand on it]
  // Leaves and flowers at (u, y, d) of a wall: `V` leads from there to the world. They spread over a ball, or up a wall.
  const green = (V, n, r, spot, size, kind, bloom) => {
    for (let i = 0; i < n; i++) {
      const [u, y, d, up] = spot(r), uv = window.__twigs[kind][floor(r() * 40)], s = size * (.7 + .6 * r()), a = (r() - .5) * 2.4, c = .55 + .5 * r(), lean = .25 + .5 * r();
      const base = V(u, y, d), side = V(u + Math.cos(a) * s / 2, y - Math.sin(a) * s / 2 * .6, d + (r() - .5) * s * .5).map((q, j) => q - base[j]), rise = V(u + Math.sin(a) * s * up, y + Math.cos(a) * s * up + .02, d + lean * s).map((q, j) => q - base[j]);
      const P = [base.map((q, j) => q - side[j]), base.map((q, j) => q + side[j]), base.map((q, j) => q + side[j] + rise[j]), base.map((q, j) => q - side[j] + rise[j])], o = V(u, y, d + 1).map((q, j) => q - base[j]), no = [o[0], .55, o[2]].map((q) => q / 1.141);
      for (const k of [0, 1, 2, 0, 2, 3]) soup.leaf.push(...P[k], ...no, ...uv[k], c, c, c, 0, 0, 0);
      if (bloom && r() < bloom[3]) for (let f = 0; f < 3; f++) { const p = V(u + (r() - .5) * s, y + (r() - .2) * s, d + lean * s * (.6 + .5 * r())), w = .022 + .014 * r(); for (let e = 0; e < 3; e++) { const g = e * 2.094 + r(), t = [[0, 0], [Math.cos(g), Math.sin(g)], [Math.cos(g + .9), Math.sin(g + .9)]].map(([x, z]) => V(0, z * w, 0).map((q, j) => q - V(0, 0, 0)[j] + (V(x * w, 0, 0)[j] - V(0, 0, 0)[j]) + p[j])); for (const q of t) soup.plain.push(...q, ...no, 0, 0, ...bloom.slice(0, 3), 0, 0, 0); } }
    }
  };
  const BLOOM = [[.52, .03, .20, .75], [.60, .05, .04, .5], [.62, .56, .50, .4], [.48, .10, .42, .6], null];
  let q2 = null; // the dice of the house in hand
  const beside = (p, far) => stands.some(([x, , z]) => hypot(x - p[0], z - p[2]) < far); // is something there already
  const pot = (V, land, u, d, size, r) => { // a pot with a plant, on the ground beside a wall
    const p = V(u, land(u), d); if (!course && beside(p, .36)) return;
    const at = new T.Matrix4().compose(new T.Vector3(...p), new T.Quaternion().setFromAxisAngle(new T.Vector3(0, 1, 0), r() * 6), new T.Vector3(2.5 * size, 2.5 * size, 2.5 * size)); roll.pots++;
    for (const [g, m] of S.kinds.pot.parts) add(kindOf(typeof m === 'string' ? M[m] : m), lighter(g, 4), at, {tint: [1, 1, 1]});
    const y = p[1] + .42 * size, kind = r() < .5 ? 'carob' : 'olive', tall = 1 + r() * .9;
    green(V, 26, r, (r) => { const a = r() * 6.28, w = Math.sqrt(r()) * .16 * size; return [u + Math.cos(a) * w, y + r() * .34 * size * tall, d + Math.sin(a) * w * .7, .9]; }, .26 * size, kind, BLOOM[floor(r() * 5)]);
    stands.push([p[0], p[1], p[2], .2 * size]);
  };
  // ---- what lies and grows at the foot of a wall and on the paving (the free roaming only)
  const flat = (kind, x, y, z, a, w, d, c, high = .008) => { // a low plate on the ground, turned by `a`
    const u = [Math.cos(a), Math.sin(a)], v = [-u[1], u[0]], P = [[-1, -1], [-1, 1], [1, 1], [1, -1]].map(([i, j]) => [x + u[0] * i * w / 2 + v[0] * j * d / 2, z + u[1] * i * w / 2 + v[1] * j * d / 2]);
    for (const k of [0, 1, 2, 0, 2, 3]) soup[kind].push(P[k][0], y + high, P[k][1], 0, 1, 0, P[k][0], P[k][1], ...c, 0, 0, 0);
  };
  const fallen = (x, z, wide, n, colours, r) => { for (let i = 0; i < n; i++) { const a = r() * 6.28, e = wide * Math.sqrt(r()), X = x + Math.cos(a) * e, Z = z + Math.sin(a) * e; flat('plain', X, G.at(X, Z), Z, r() * 3, .022 + .018 * r(), .016 + .014 * r(), colours[floor(r() * colours.length)].map((q) => q * (.7 + .5 * r())), .006 + .004 * r()); } };
  const bicycle = (V, land, u, r) => { // leaning on a wall, along it. Measures of a city bicycle: wheels of 0.68 m, 1.05 m between them
    const y = land(u), paint = [[.05, .13, .22], [.28, .05, .04], [.07, .07, .08], [.06, .20, .15]][floor(r() * 4)], dark = [.03, .03, .03], steel = [.45, .45, .45], tilt = .17, R = .34, way = r() < .5 ? 1 : -1;
    const at = (a, h, side = 0) => { const q = V(u + a * way, 0, .30 - h * tilt + side); return new T.Vector3(q[0], y + h, q[2]); };
    const tube = (p, q, w, c, kind = 'metal') => { const d = q.clone().sub(p), l = d.length(); add(kind, new T.CylinderGeometry(w, w, l, 6, 1), new T.Matrix4().compose(p.clone().add(q).multiplyScalar(.5), new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), d.divideScalar(l)), new T.Vector3(1, 1, 1)), {tint: c}); };
    for (const a of [-.525, .525]) { // a wheel: tyre, rim and spokes, all in the leaning plane
      const ring = (rad, w, c) => { for (let i = 0; i < 18; i++) { const f = i / 18 * 2 * PI, g = (i + 1) / 18 * 2 * PI; tube(at(a + Math.cos(f) * rad, R + Math.sin(f) * rad), at(a + Math.cos(g) * rad, R + Math.sin(g) * rad), w, c); } };
      ring(R - .017, .017, dark); ring(R - .042, .008, steel); for (let i = 0; i < 10; i++) { const f = i / 10 * 2 * PI + .1; tube(at(a, R), at(a + Math.cos(f) * (R - .045), R + Math.sin(f) * (R - .045)), .0022, steel); }
    }
    const back = at(-.525, R), front = at(.525, R), crank = at(-.10, .29), seat = at(-.24, .78), head = at(.33, .80), neck = at(.36, .69);
    for (const [p, q, w] of [[crank, seat, .016], [crank, neck, .018], [seat, head, .015], [back, crank, .010], [back, seat, .009], [neck, front, .012], [neck, head, .018]]) tube(p, q, w, paint);
    tube(seat, at(-.27, .92), .012, steel); tube(at(-.40, .93), at(-.14, .94), .035, dark); tube(at(-.38, .93, .05), at(-.38, .93, -.05), .03, dark);
    tube(head, at(.34, .95), .012, steel); tube(at(.34, .95, .27), at(.34, .95, -.05), .011, steel); tube(at(.34, .95, .27), at(.30, .95, .36), .016, dark);
    tube(at(-.10, .29, -.05), at(-.10, .29, .06), .05, steel); tube(at(-.10, .29, .07), at(.02, .17, .07), .008, steel); tube(at(.02, .17, .07), at(.02, .17, .15), .014, dark); // crank and pedal
    roll.bicycles = (roll.bicycles || 0) + 1;
  };
  // a bush: cards of leaves over a ball, standing on `y`; `high` is its height
  const bush = (V, u, y, d, high, wide, r, bloom) => { const kind = r() < .55 ? 'olive' : 'carob'; green(V, round(16 + 60 * high * wide), r, (r) => { const a = r() * 6.28, k = Math.sqrt(r()), h = r(); return [u + Math.cos(a) * k * wide * (1 - h * .35), y + h * high * .8, d + Math.sin(a) * k * wide * .7 * (1 - h * .35), .9]; }, .17 + .06 * r(), kind, bloom); };
  const lanterns = []; // what gives light at night: [x, y, z, power], over the doors and on the walls of the alleys
  const glow = (V, u, y, d, w, h) => { const q = V(u, 0, d); add('plain', new T.CylinderGeometry(w, w * .72, h, 6), new T.Matrix4().setPosition(q[0], y, q[2]), {tint: [.95, .78, .5], shine: 1}); };
  const SOIL = [.13, .085, .05], slabs = []; // what is low and wide enough to walk on: [x, z, its axis, half its length and depth, the height of its top at both ends]
  // the market's lanes and the way to it, each three metres, where no house stands
  const walks = () => [...market.lanes.map((q) => q[1]), path].flatMap((line) => line.slice(1).flatMap((q, i) => { const p = line[i], n = Math.ceil(hypot(q[0] - p[0], q[1] - p[1]) / 3); return Array.from({length: n}, (_, k) => [lerp(p[0], q[0], k / n), lerp(p[1], q[1], k / n)]); }))
    .filter(([x, z]) => !near.some((h) => hypot(h.cx - x, h.cz - z) < h.r + 1 && inside(h.p, x, z))).map(([x, z]) => [x, z, G.at(x, z)]);
  const ways = (L.streets || []).concat(market ? walks() : []), onWay = (x, z, far) => ways.some(([a, b]) => hypot(a - x, b - z) < far);
  const bed = ({V, land, u0, u1, lo, box, tone}) => { // a strip of garden along a wall, behind a low edge of stone
    const r = q2, deep = .62 + .22 * r(), high = .15 + .03 * r(), stone = tone.map((q) => q * .92), shade = (k) => stone.map((q) => q * k); roll.beds = (roll.beds || 0) + 1;
    for (let u = u0; u < u1 - .01; u += .5) { // it follows the slope in steps, a stone at a time
      const e = min(u + .5, u1), g = lerp(land(u0), land(u1), ((u + e) / 2 - u0) / (u1 - u0));
      box('plaster', u + .006, e - .006, g - .3, g + high, deep, deep + .13, shade(.88 + .2 * r()), .5); box('plain', u, e, g - .1, g + high - .012, .0, deep, SOIL);
    }
    { const m = V((u0 + u1) / 2, 0, (deep + .13) / 2), a = V(0, 0, 0), b = V(1, 0, 0); slabs.push([m[0], m[2], b[0] - a[0], b[2] - a[2], (u1 - u0) / 2 + .12, (deep + .13) / 2, land(u0) + high, land(u1) + high]); }
    for (const u of [u0 - .12, u1]) { const g = land(u); box('plaster', u, u + .12, g - .3, g + high, .0, deep + .13, stone, .5); }
    const same = r() < .5 ? BLOOM[floor(r() * 5)] : null;
    for (let u = u0 + .1; u < u1 - .05; u += .16 + .1 * r()) bush(V, u, land(u) + high - .09, deep * (.15 + .7 * r()), .12 + .08 * r(), .13, r, null); // low herbs cover the soil
    for (let u = u0 + .2; u < u1 - .15; u += .26 + .26 * r()) { const g = land(u) + high - .08; bush(V, u, g, deep * (.35 + .3 * r()), .22 + .55 * r() * r() + (r() < .18 ? .35 : 0), .2 + .1 * r(), r, r() < .6 ? same || BLOOM[floor(r() * 5)] : null); }
  };
  // ---- the market. A street wall in it is a row of shops, three metres each: a roller shutter in its box, a board over it, an awning, and before it
  // boards of fruit and vegetables with the full crates under them, which is what a cat sees. No names and no paintings: those belong to people.
  const upper = (g) => { // a fruit, smooth, without its lowest part, which lies in the heap
    const q = g.index ? g.toNonIndexed() : g, P = q.attributes.position, p = []; for (let i = 0; i < P.count; i += 3) if (P.getY(i) + P.getY(i + 1) + P.getY(i + 2) > -1.2) for (let k = 0; k < 3; k++) p.push(P.getX(i + k), P.getY(i + k), P.getZ(i + k));
    const o = new T.BufferGeometry(); o.setAttribute('position', new T.Float32BufferAttribute(p, 3)); o.setAttribute('normal', new T.Float32BufferAttribute(p, 3)); return o; };
  const ball = upper(new T.IcosahedronGeometry(1, 0)), round_ = upper(new T.SphereGeometry(1, 7, 4));
  const GOODS = [[.86, .30, .03, .042], [.80, .55, .03, .038], [.62, .04, .03, .040], [.20, .36, .06, .034], [.10, .02, .07, .055], [.60, .09, .03, .036], [.34, .44, .12, .062], [.46, .34, .18, .040], [.72, .62, .40, .036]]; // oranges, lemons, tomatoes, cucumbers, aubergines, apples, cabbages, potatoes, onions
  const SPICE = [[.45, .05, .02], [.70, .38, .03], [.30, .14, .04], [.24, .26, .06], [.66, .48, .16]], CLOTHS = [[.50, .07, .05], [.05, .24, .12], [.06, .13, .33], [.60, .55, .44], [.42, .38, .32]], ROLLS = [[.30, .33, .34], [.13, .24, .30], [.24, .12, .08], [.12, .22, .16], [.42, .40, .36]];
  const CRATES = [[.03, .03, .035], [.04, .16, .08], [.05, .10, .26], [.34, .05, .04], [.44, .30, .16]];
  const roll2 = roll.shops = {};
  const shops = ({len, V, land, covered, lo, box, face, lane}) => {
    const r = q2, trade = !['אגריפס', 'יפו', 'הקו האדום'].includes(lane), n = max(1, round(len / 3.1)), w = len / n;
    const crate = (u, d, y, c) => { // a picking crate of plastic, sixty by forty
      const [a, b, e, f] = [u - .28, u + .28, d - .19, d + .19]; box('plain', a + .012, b - .012, y, y + .27, e + .012, f - .012, c.map((q) => q * .16));
      for (const [p, q] of [[0, .035], [.075, .10], [.14, .165], [.205, .23], [.265, .30]]) box('plain', a, b, y + p, y + q, e, f, c);
    };
    const heap = (u, d, y, hu, hd, [cr, cg, cb, size], tilt) => { // a board of one kind, and a ridge along its middle
      const s = max(.054, size * 1.2); for (const [layer, k] of [[0, 1], [1, .6]]) for (let a = -hu * k; a <= hu * k; a += s * 2.2) for (let b = -hd * k; b <= hd * k; b += s * 2.2) {
        const q = V(u + a + (r() - .5) * s * .7, 0, d + b + (r() - .5) * s * .7), t = .8 + .35 * r();
        add('plain', b > hd * k - s * 2.2 && hd > .2 ? round_ : ball, new T.Matrix4().makeScale(s, s, s).setPosition(q[0], y + s * (.8 + 1.35 * layer) - b * tilt, q[2]), {tint: [cr * t, cg * t, cb * t]});
      }
    };
    const room = (u) => { let d = .4; while (d < 6 && !near.some((h) => { const q = V(u, 0, d); return hypot(h.cx - q[0], h.cz - q[2]) < h.r + 1 && inside(h.p, q[0], q[2]); })) d += .2; return d; };
    const keep = (u, d, rad, high) => { const q = V(u, 0, d); stands.push([q[0], land(u), q[2], rad, ...high ? [high] : []]); };
    for (let i = 0; i < n; i++) {
      const u0 = i * w + .14, u1 = (i + 1) * w - .14, mid = (u0 + u1) / 2, g = land(mid), wide = u1 - u0;
      if (g - lo > 1.6 || wide < 1.4 || covered(mid, g + 1)) continue;
      const free = min(room(u0 + .3), room(mid), room(u1 - .3)), deep = min(.85, (free - 1.5) / 2), dice = r(), what = !trade || deep < .5 ? dice < .5 ? 'shut' : 'room' : dice < .40 ? 'fruit' : dice < .50 ? 'spice' : dice < .72 ? 'shut' : 'room';
      const top = g + 2.5, roll = ROLLS[floor(r() * ROLLS.length)], iron = [.16, .17, .17], cloth = CLOTHS[floor(r() * CLOTHS.length)], foot = min(land(u0), land(u1)) - .2;
      for (const [a, b] of [[u0 - .05, u0 + .04], [u1 - .04, u1 + .05]]) box('metal', a, b, foot, top, 0, .11, iron);
      box('metal', u0 - .05, u1 + .05, top, top + .34, 0, .30, roll); // the box it rolls into
      if (r() < .8) box('plain', u0, u1, top + .40, top + .86, 0, .09, [[.52, .47, .36], [.06, .16, .24], [.34, .07, .05], [.07, .18, .11], [.55, .55, .52]][floor(r() * 5)]); // a board, with nothing written on it
      if (what === 'shut') for (let y = foot; y < top; y += .095) face('metal', [[u0, y, .055], [u1, y, .055], [u1, y + .048, .085], [u0, y + .048, .085]], roll), face('metal', [[u0, y + .048, .085], [u1, y + .048, .085], [u1, y + .095, .055], [u0, y + .095, .055]], roll);
      else { // open: a dark room with its shelves
        box('plain', u0, u1, foot, top, .0, .03, [.13, .105, .08]);
        const back = what === 'room' ? r() < .5 ? 'bar' : 'shelves' : what === 'fruit' && r() < .62 ? 'rack' : 'shelves';
        if (back === 'rack') for (const [y, d] of [[g + 1.06, .22], [g + 1.52, .14]]) { // more boards of produce, standing up the wall
          for (let u = u0 + .12; u < u1 - .5; u += .62) { face('wood', [[u, y - .12, d + .17], [u + .58, y - .12, d + .17], [u + .58, y + .1, d - .1], [u, y + .1, d - .1]], [.46, .36, .25], .7); box('wood', u, u + .58, y - .17, y - .09, d + .165, d + .185, [.48, .37, .25], .7); heap(u + .29, d + .03, y, .23, .11, GOODS[floor(r() * GOODS.length)], .75); }
        }
        else if (back === 'bar') { // a counter of tiles, bottles behind it
          const tile = [[.10, .20, .26], [.42, .38, .30], [.22, .10, .07]][floor(r() * 3)]; box('plain', u0 + .15, u1 - .6, foot, g + 1.02, .03, .34, tile); box('wood', u0 + .1, u1 - .55, g + 1.02, g + 1.07, .03, .42, [.34, .22, .13], .7);
          for (const y of [g + 1.42, g + 1.78]) { box('wood', u0 + .2, u1 - .2, y, y + .025, .03, .16, [.34, .22, .13], .7); for (let u = u0 + .26; u < u1 - .25; u += .1 + .05 * r()) box('glass', u, u + .06, y + .025, y + .2 + .08 * r(), .07, .13, [[.10, .16, .07], [.22, .10, .03], [.20, .22, .22]][floor(r() * 3)]); }
        }
        else for (let y = g + .62; y < top - .3; y += .46) { box('wood', u0 + .1, u1 - .1, y, y + .03, .03, .30, [.42, .32, .22], .7); for (let u = u0 + .2; u < u1 - .2;) { const a = .09 + .17 * r(), e = .12 + .2 * r(), c = r() < .4 ? [.30 * r() + .12, .20 * r() + .08, .12 * r() + .05] : [[.45, .40, .32], [.30, .22, .13], [.52, .50, .46]][floor(r() * 3)]; if (r() < .85) box('plain', u, u + a, y + .03, y + .03 + e, .06, .24, c); u += a + .02; } }
      }
      if (what !== 'shut' && free > 2.4) { // an awning on two arms, its stripes woven in
        const out = min(1.7, free * .42), y1 = top + .34, y2 = top - .12, k = max(4, round(wide / .28)), plain = r() < .45, pale = [.62, .58, .50];
        for (let j = 0; j < k; j++) { const a = u0 + wide * j / k, b = u0 + wide * (j + 1) / k, c = plain || j % 2 ? cloth : pale; face('plain', [[a, y2, out], [b, y2, out], [b, y1, .1], [a, y1, .1]], c); face('plain', [[b, y2 - .01, out], [a, y2 - .01, out], [a, y1 - .01, .1], [b, y1 - .01, .1]], c.map((q) => q * .8)); box('plain', a, b, y2 - .20, y2, out - .006, out + .006, c); }
        for (const u of [u0 + .06, u1 - .06]) face('metal', [[u - .015, top - .55, .1], [u + .015, top - .55, .1], [u + .015, y2 - .02, out], [u - .015, y2 - .02, out]], iron);
      }
      if (what === 'fruit') {
        const k = max(2, round(wide / .78)), s = wide / k, y = g + .70, tilt = .30; let kind = floor(r() * GOODS.length);
        box('wood', u0 + .04, u1 - .04, y - .16, y - .11, .36, .36 + deep, [.46, .35, .24], .7);
        for (const u of [u0 + .1, u1 - .1]) for (const d of [.42, .30 + deep]) box('metal', u - .018, u + .018, land(u) - .1, y - .15, d - .018, d + .018, iron);
        for (let j = 0; j < k; j++) {
          const u = u0 + s * (j + .5), goods = GOODS[kind = (kind + 1 + floor(r() * 3)) % GOODS.length], m = .36 + deep / 2, hu = s / 2 - .04, hd = deep / 2 - .04;
          face('wood', [[u - hu, y - hd * tilt, m + hd], [u + hu, y - hd * tilt, m + hd], [u + hu, y + hd * tilt, m - hd], [u - hu, y + hd * tilt, m - hd]], [.50, .39, .27], .7);
          box('wood', u - hu - .03, u + hu + .03, y - hd * tilt - .07, y - hd * tilt + .025, m + hd, m + hd + .02, [.50, .38, .25], .7); // a low lip: the fruit stands over it
          face('wood', [[u + hu, y - hd * tilt - .02, m + hd], [u + hu, y - hd * tilt + .05, m + hd], [u + hu, y + hd * tilt + .05, m - hd], [u + hu, y + hd * tilt - .02, m - hd]], [.46, .35, .23], .7);
          heap(u, m, y, hu - goods[3], hd - goods[3], goods, tilt);
          const c = CRATES[floor(r() * 5)], ground = land(u); if (r() < .85) { crate(u, .36 + deep - .24, ground, c); } // under the board
          if (r() < .18) box('wood', u - .09, u + .09, y + .22, y + .36, m, m + .006, [.75, .72, .62], 2); // a card for the price, empty
          keep(u, .36 + deep / 2, .32, .66);
        }
        { const q = V(mid, 0, .36 + deep); fallen(q[0], q[2], 1.1, 16, [[.16, .30, .06], [.30, .38, .12], [.50, .36, .18]], r); }
      } else if (what === 'spice') for (let u = u0 + .32; u < u1 - .25; u += .56) for (const d of deep > .8 ? [.42, .92] : [.42]) { // open sacks, each with its heap
        const q = V(u, 0, d), y = land(u), c = SPICE[floor(r() * 5)], t = .8 + .3 * r();
        add('plain', new T.CylinderGeometry(.24, .21, .46, 11, 1, true), new T.Matrix4().setPosition(q[0], y + .23, q[2]), {tint: [.46, .36, .22]}); add('plain', new T.TorusGeometry(.235, .03, 5, 11).rotateX(PI / 2), new T.Matrix4().setPosition(q[0], y + .46, q[2]), {tint: [.50, .40, .26]}); add('plain', new T.ConeGeometry(.225, .24, 12), new T.Matrix4().setPosition(q[0], y + .55, q[2]), {tint: c.map((v) => v * t)}); keep(u, d, .24, .6);
      }
      else if (what === 'room' && trade && free > 3.4) for (let u = u0 + .5; u < u1 - .3; u += 1.3) { // a bar by night: a round table and two stools
        const q = V(u, 0, .62), y = land(u); add('metal', new T.CylinderGeometry(.27, .27, .025, 16), new T.Matrix4().setPosition(q[0], y + .72, q[2]), {tint: [.20, .19, .18]}); add('metal', new T.CylinderGeometry(.022, .022, .71, 8), new T.Matrix4().setPosition(q[0], y + .36, q[2]), {tint: iron}); add('metal', new T.CylinderGeometry(.19, .2, .02, 14), new T.Matrix4().setPosition(q[0], y + .01, q[2]), {tint: iron}); keep(u, .62, .2);
        for (const e of [-.46, .46]) { const p = V(u + e, 0, .6), a = land(u + e); add('wood', new T.CylinderGeometry(.155, .155, .03, 14), new T.Matrix4().setPosition(p[0], a + .46, p[2]), {tint: [.46, .32, .2]}); for (const [x, z] of [[-.11, -.11], [.11, -.11], [.11, .11], [-.11, .11]]) add('metal', new T.CylinderGeometry(.01, .01, .45, 5), new T.Matrix4().setPosition(p[0] + x, a + .225, p[2] + z), {tint: iron}); keep(u + e, .6, .17, .47); }
      }
      else if (r() < .55) { const c = CRATES[floor(r() * 5)], u = u0 + .35 + (wide - .7) * r(), k = 2 + floor(r() * 4); for (let j = 0; j < k; j++) crate(u + (r() - .5) * .03, .36, land(u) + j * .305, c); keep(u, .36, .3, k * .305); } // empty crates wait for the morning
      if (what !== 'shut') for (const u of what === 'fruit' ? [u0 + wide * .28, u1 - wide * .28] : [mid]) { // a bare bulb on its wire
        const d = min(.9, free * .3); box('metal', u - .004, u + .004, top - .22, top + .2, d - .004, d + .004, [.04, .04, .04]); glow(V, u, top - .27, d, .045, .09);
      }
      if (what !== 'shut') { const q = V(mid, 0, min(.9, free * .3)); lanterns.push([q[0], top - .3, q[2], .85]); }
      roll2[what] = (roll2[what] || 0) + 1;
    }
  };
  const foot = ({len, V, land, covered, lo, box, tone, cols, cw, high}) => { // weeds in the joint between wall and paving, as they grow where nobody steps; a grate; a bicycle
    const r = q2, door = (u) => { const q = V(u, 0, .75); return sills.some(([x, z]) => hypot(x - q[0], z - q[2]) < .95); }, free = (u) => { const g = land(u); return g - lo < .75 && !covered(u, g + .4) && !climb(V, u); };
    if (len > 3) { // a street lantern on an iron arm, between two columns of windows, where no other lamp is near
      const u = cols > 1 ? cw * (1 + floor(r() * (cols - 1))) : .45, g = land(u), y = g + min(3.15, high - (g - lo) - .55), q = V(u, 0, .5);
      if (high - (g - lo) > 3.1 && !covered(u, y) && !climb(V, u) && !lanterns.some((l) => hypot(l[0] - q[0], l[2] - q[2]) < (l[3] > 1 ? 9.5 : 5.5))) {
        const iron = [.05, .05, .05]; box('metal', u - .012, u + .012, y + .18, y + .205, 0, .5, iron); box('metal', u - .03, u + .03, y - .12, y + .26, 0, .02, iron);
        for (let i = 0; i < 5; i++) { const a = i / 5, b = (i + 1) / 5; box('metal', u - .008, u + .008, y - .08 + .26 * a * a, y - .08 + .26 * b * b + .012, .42 * a, .42 * b, iron); }
        glow(V, u, y, .5, .085, .24); { const p = V(u, 0, .5); add('metal', new T.ConeGeometry(.135, .1, 6), new T.Matrix4().setPosition(p[0], y + .165, p[2]), {tint: iron}); add('metal', new T.CylinderGeometry(.06, .035, .05, 6), new T.Matrix4().setPosition(p[0], y - .14, p[2]), {tint: iron}); }
        lanterns.push([q[0], y - .05, q[2], 1.15]); roll.lanterns = (roll.lanterns || 0) + 1;
      }
    }
    // beds first: where three metres of wall and more stand free, nobody walks and no door opens
    const apart = (u) => free(u) && !door(u) && !stands.some(([x, , z]) => { const q = V(u, 0, .35); return hypot(x - q[0], z - q[2]) < .62; }) && (() => { const q = V(u, 0, .6), w = V(u, 0, 2.3); return !onWay(q[0], q[2], 1.15) && !near.some((h) => inside(h.p, w[0], w[2])); })();
    const beds = [];
    for (let u = .5; u < len - 2.2 && beds.length < 2;) { let e = u; while (e < min(len - .5, u + 5.2) && apart(e)) e += .25; if (e - u > 1.9 && r() < .62) { const a = u + .2, b = min(e - .25, a + 1.6 + 3 * r()); bed({V, land, u0: a, u1: b, lo, box, tone}); beds.push([a - .2, b + .2]); u = b + 1.6; } else u = max(e, u) + .5; }
    const inBed = (u) => beds.some(([a, b]) => u > a && u < b);
    for (let u = .15 + r() * .6; u < len - .1; u += .25 + 1.5 * r() * r() + (r() < .25 ? 1.4 : 0)) {
      if (!free(u) || door(u) || inBed(u)) continue;
      const g = land(u), big = r() < .3 ? 2.6 : 1.1 + .7 * r();
      green(V, big > 1.5 ? 9 : 5, r, (r) => [u + (r() - .5) * .22 * big, g - .015, .015 + .07 * r() * big, .85], .085 * big, r() < .6 ? 'olive' : 'carob', r() < .16 ? [.62, .50, .05, .35] : null);
      for (let i = 0; i < 7; i++) { const a = u + (r() - .5) * .3, d = .012 + .09 * r(), h = (.05 + .09 * r()) * big, w = .004 + .003 * r(), lean = (r() - .5) * .07, c = [.16 + .1 * r(), .22 + .1 * r(), .06], P = [V(a - w, g, d), V(a + w, g, d), V(a + lean, g + h, d + .02)], no = V(0, 0, 1).map((q, k) => q - V(0, 0, 0)[k]);
        for (const k of [0, 1, 2]) soup.grass.push(...P[k], no[0] * .5, .86, no[2] * .5, 0, 0, ...c.map((q) => q * (k === 2 ? 1 : .5)), 0, k === 2 ? h : 0, 0); }
      roll.weeds = (roll.weeds || 0) + 1;
    }
    const u = len * (.25 + .5 * r()), clear = (k) => free(u + k) && !inBed(u + k) && !door(u + k) && !stands.some(([x, , z]) => { const q = V(u + k, 0, .3); return hypot(x - q[0], z - q[2]) < .5; });
    if (len > 3.4 && r() < .5 && u > 1.1 && u < len - 1.1 && [-.9, -.45, 0, .45, .9].every(clear)) { bicycle(V, land, u, r); const m = V(u, 0, .2); for (const k of [-.5, 0, .5]) { const q = V(u + k, 0, .2); stands.push([q[0], land(u + k), q[2], .17]); } }
  };
  // The climb of the courtyard (World/CourtyardLedges.swift) goes up this wall: nothing else is put there.
  const climb = (V, u) => { if (course) return false; const p = V(u, 0, 0), x = p[0] - cx - 8.1, z = p[2] - cz - 6, l = hypot(1.7, 27.1), along = (x * -1.7 + z * -27.1) / l, out = (x * -27.1 + z * 1.7) / l; return along > -1 && along < 11.2 && Math.abs(out) < 1; };
  // what people of Nahlaot add to a door and to a window
  const dress = ({door, l, R, b, t, g, f, mid, wx, cw, u0, y0, bow, pale, box, V, covered}) => {
    const r = q2, land = (u) => { const q = V(u, 0, .3); return G.at(q[0], q[2]); };
    if (climb(V, mid)) return;
    if (door) {
      box('metal', R + .045, R + .068, b + 1.38, b + 1.50, .03, .045, [.62, .60, .54]);                                                                   // a mezuza, on the right as one comes in
      box('plain', R + .24, R + .42, b + 1.55, b + 1.67, 0, .012, [.80, .80, .78]); box('plain', R + .252, R + .408, b + 1.562, b + 1.658, .012, .015, [.03, .12, .42]);  // the blue plate of the number
      box('metal', mid - .02, mid + .02, t + .30, t + .34, 0, .16, [.05, .05, .05]); box('metal', mid - .075, mid + .075, t + .27, t + .29, .09, .24, [.05, .05, .05]); glow(V, mid, t + .18, .165, .062, .18); { const q = V(mid, 0, .2); lanterns.push([q[0], t + .1, q[2], .55]); } // a lamp
      if (r() < .75 && !covered(l - .5, b + .4)) pot(V, land, l - .46, .25, .75 + .35 * r(), r); if (r() < .5 && !covered(R + .5, b + .4)) pot(V, land, R + .46, .25, .65 + .4 * r(), r); if (r() < .3 && !covered(l - 1, b + .4)) pot(V, land, l - .9, .22, .55 + .2 * r(), r);
      if (r() < .45) { // a glazed tile beside the door, of our own pattern: white, a blue border, a turquoise middle
        roll.tiles++; const u = l - .34, y = b + 1.42;
        box('plain', u, u + .2, y, y + .2, 0, .014, [.88, .87, .82]); box('plain', u + .025, u + .175, y + .025, y + .175, .014, .018, [.05, .16, .45]); box('plain', u + .06, u + .14, y + .06, y + .14, .018, .021, [.10, .45, .48]);
      }
      box('plain', l + .06, R - .06, g + .005, g + .025, .36, .78, [.30, .24, .17]); // the mat, worn where feet land
      return;
    }
    if (r() < .24) { // a box of flowers under the window
      const w = min(wx + .06, cw / 2 - .08), y = b + .0, clay = r() < .6 ? [.40, .16, .08] : [.10, .20, .16]; roll.boxes++;
      box('plaster', mid - w, mid + w, y, y + .17, .10, .30, clay, .5); for (const s of [-w + .1, w - .13]) box('metal', mid + s, mid + s + .03, y - .03, y, 0, .30, [.05, .05, .05]);
      const bloom = BLOOM[floor(r() * 5)], hang = r() < .5 ? .25 : 0; green(V, 24, r, (r) => [mid + (r() * 2 - 1) * (w - .06), y + .13 - hang * r(), .16 + .14 * r(), .8], .22, r() < .5 ? 'carob' : 'olive', bloom);
    } else if (f && r() < .20 && cw / 2 - wx > .42) { // an air conditioner and its pipe
      const a = mid + wx + .06, e = min(a + .74, u0 + cw + .3), y = b - .15; roll.coolers++;
      box('metal', a, e, y, y + .52, .07, .35, [.62, .61, .57]); box('metal', a + .05, a + .50, y + .05, y + .47, .35, .356, [.10, .10, .10]); for (let i = 0; i < 6; i++) box('metal', a + .05, a + .50, y + .075 + i * .07, y + .095 + i * .07, .356, .362, [.55, .54, .50]);
      for (const s of [.08, .6]) box('metal', a + s, a + s + .03, y - .03, y, 0, .34, [.30, .30, .30]); box('plaster', e - .1, e - .04, y0 - .2, y + .1, 0, .05, pale, .5);
    } else if (f && r() < .30) { // washing on a line under the window, as the courtyards have always had it
      roll.laundry++; const y = b - .06, w = min(wx + .34, cw / 2 - .06), cloth = [[.92, .90, .84], [.62, .72, .80], [.85, .68, .42], [.94, .92, .88], [.70, .34, .26], [.55, .62, .52]];
      for (const s of [-1, 1]) box('metal', mid + s * w - .012, mid + s * w + .012, y - .02, y + .02, 0, .34, [.30, .30, .30]);
      box('metal', mid - w, mid + w, y + .005, y + .02, .315, .33, [.55, .54, .50]);
      let u = mid - w + .04;
      while (u < mid + w - .3) { const cw2 = .34 + .3 * r(), h = .42 + .38 * r(), c = cloth[floor(r() * cloth.length)];
        box('plain', u, u + cw2, y - h, y, .305, .325, c); box('plain', u, u + cw2, y - .05, y, .325, .34, c.map((q) => q * .92)); // folded over the line
        u += cw2 + .07 + .1 * r(); }
    }
  };
  // what stands or climbs between the windows: a climber, gas for the kitchen, a stone bench, the cabinet of the electricity
  const corners = ({len, cols, cw, box, V, covered, land, fh, lo, floors, tone}) => {
    const r = q2; if (len < 3.4) return;
    const u = cols > 1 ? cw * (1 + floor(r() * (cols - 1))) : .55, g = land(u), free = g - lo < .75 && !covered(u, g + .6) && !covered(u - .6, g + .6) && !covered(u + .6, g + .6), what = r();
    if (!free || climb(V, u)) return;
    if (what < .20) {
      const high = min(fh * floors - .4, 2.6 + r() * 2.4), wide = .45 + .35 * r(), bloom = r() < .6 ? BLOOM[0] : BLOOM[2], bend = (r() - .5) * .8; roll.climbers++;
      for (let i = 0; i < 9; i++) { const y = g + high * .8 * i / 9, w = .028 - .0022 * i, x = u + bend * (i / 9) ** 2 + .04 * Math.sin(i * 1.9), x2 = u + bend * ((i + 1) / 9) ** 2 + .04 * Math.sin(i * 1.9 + 1.9); box('bark', min(x, x2) - w, max(x, x2) + w, y - .02, y + high * .8 / 9 + .02, .0, .05, [.5, .5, .5]); }
      if (!course && bloom) { const q = V(u + bend * .6, 0, .35); fallen(q[0], q[2], .95, 70, [bloom.slice(0, 3)], r); }
      green(V, round(130 * wide * high / 1.6), r, (r) => { const k = r() ** .75; return [u + bend * k * k + (r() + r() - 1) * wide * (.45 + .9 * k), g + .35 + (high - .35) * k, .03 + .10 * r(), .75]; }, .30, 'carob', bloom);
      if (r() < .6) pot(V, land, u + .42, .24, .8, r);
    } else if (what < .32) {
      roll.gas++; const tube = new T.CylinderGeometry(.155, .155, 1.0, 14), cap = new T.SphereGeometry(.155, 14, 5, 0, 6.2832, 0, 1.5708), neck = new T.CylinderGeometry(.06, .06, .16, 10);
      for (const s of [-.18, .18]) { const p = V(u + s, land(u + s), .22), M4 = (y, k = 1) => new T.Matrix4().makeScale(1, k, 1).setPosition(p[0], p[1] + y, p[2]), c = [.36, .37, .36]; add('metal', tube, M4(.53), {tint: c}); add('metal', cap, M4(1.03, .7), {tint: c}); add('metal', neck, M4(1.2), {tint: [.25, .25, .24]}); stands.push([p[0], p[1], p[2], .17]); }
      box('metal', u - .2, u + .2, g + 1.38, g + 1.40, .02, .04, [.45, .28, .16]); box('metal', u + .18, u + .20, g + 1.2, g + 1.4, .02, .22, [.45, .28, .16]); box('metal', u - .20, u - .18, g + 1.2, g + 1.4, .02, .22, [.45, .28, .16]);
    } else if (what < .44) { if (!course && [-.6, 0, .6].some((s) => beside(V(u + s, 0, .24), .42))) return; roll.benches++; const y = g + .42; for (const s of [-.62, .42]) box('plaster', u + s, u + s + .2, g - .3, y - .08, .05, .36, tone.map((q) => q * .9), .5); box('plaster', u - .72, u + .72, y - .08, y, .02, .42, tone, .5); for (const s of [-.5, 0, .5]) { const p = V(u + s, g, .24); stands.push([p[0], p[1], p[2], .2, .42]); } if (r() < .5) pot(V, land, u + 1.0, .24, .8, r); }
    else if (what < .58) { box('metal', u - .28, u + .28, g + .55, g + 1.35, 0, .2, [.50, .49, .44]); box('metal', u - .005, u + .005, g + .58, g + 1.32, .2, .204, [.15, .15, .14]); box('metal', u + .05, u + .08, g + .9, g + 1.0, .2, .22, [.1, .1, .1]); box('metal', u - .02, u + .02, g + 1.35, lo + fh - .2, .0, .03, [.12, .12, .12]); }
    else if (what < .80) { pot(V, land, u, .26, .8 + .4 * r(), r); if (r() < .6) pot(V, land, u + .48, .24, .6 + .3 * r(), r); }
    else { // crates left by the wall, one on another, with bottles in the top one
      roll.crates++; const n = 1 + floor(r() * 3), wood = [.52, .38, .22];
      for (let i = 0; i < n; i++) { const y = g + i * .34, sway = (r() - .5) * .05;
        box('wood', u - .26 + sway, u + .26 + sway, y, y + .05, .04, .46, wood, .7); box('wood', u - .26 + sway, u + .26 + sway, y + .29, y + .34, .04, .46, wood, .7);
        for (const s of [-.26, -.09, .09, .22]) box('wood', u + s + sway, u + s + .045 + sway, y, y + .34, .42, .46, wood.map((q) => q * .9), .7);
        for (const s of [-1, 1]) box('wood', u + s * .26 - .02 + sway, u + s * .26 + .02 + sway, y, y + .34, .04, .46, wood.map((q) => q * .85), .7); }
      for (let i = 0; i < 5; i++) box('glass', u - .18 + i * .09, u - .13 + i * .09, g + n * .34, g + n * .34 + .17, .16, .21, [.08, .16, .10]);
      const p = V(u, g, .25); stands.push([p[0], p[1], p[2], .3, n * .34 + .17]);
    }
  };
  near.forEach((h, id) => {
    const r = rnd(id * 977 + round(h.cx * 10)), tone = STONE[floor(r() * 6)].map((q) => q * (.86 + .16 * r())), arched = r() < .42, paint = PAINT[floor(r() * PAINT.length)], pale = tone.map((q) => min(1, q * 1.06 + .03));
    const top = (h.tris ? min(...h.tris.flat().map((q) => q[1])) : h.y > h.lo + 20 ? h.y - 9 : h.y) + h.para, high = top - h.lo;
    q2 = rnd(id * 313 + 7); const belt = q2() < .55, wires = q2() < .6; // small things have dice of their own, so that the walls stay as they were
    let edges = h.p.map((b, i) => [h.p[(i + 1) % h.p.length], b]);
    edges.forEach(([a, b], e) => {
      const len = hypot(b[0] - a[0], b[1] - a[1]);
      if (len < .05) return;
      const dx = (b[0] - a[0]) / len, dz = (b[1] - a[1]) / len, nx = -dz, nz = dx, slip = r() * 5;
      const V = (u, y, d) => [a[0] + dx * u + nx * d, y, a[1] + dz * u + nz * d];
      const put = (kind, P, no, c, uv) => { for (const [k, q] of P.entries()) soup[kind].push(...q, ...no, ...uv[k], ...c, 0, 0, 0); };
      const face = (kind, [p, q, s, t], c, scale = 1) => { // a flat piece with four corners, in (u, y, depth)
        const A = [p, q, s, t].map((k) => V(...k)), X = [0, 1, 2].map((k) => A[1][k] - A[0][k]), Y = [0, 1, 2].map((k) => A[2][k] - A[0][k]);
        let no = [X[1] * Y[2] - X[2] * Y[1], X[2] * Y[0] - X[0] * Y[2], X[0] * Y[1] - X[1] * Y[0]]; const l = hypot(...no) || 1; no = no.map((k) => k / l);
        const w = [p, q, s, t].map(([u, y, d]) => abs(no[1]) > .7 ? [u * scale, d * scale] : abs(no[0] * dx + no[2] * dz) > .7 ? [d * scale, y * scale] : [u * scale, y * scale]);
        put(kind, [A[0], A[1], A[2]], no, c, [w[0], w[1], w[2]]); put(kind, [A[0], A[2], A[3]], no, c, [w[0], w[2], w[3]]);
      };
      const box = (kind, u0, u1, y0, y1, d0, d1, c, scale = 1) => {
        face(kind, [[u0, y0, d1], [u1, y0, d1], [u1, y1, d1], [u0, y1, d1]], c, scale); face(kind, [[u0, y0, d0], [u0, y0, d1], [u0, y1, d1], [u0, y1, d0]], c, scale); face(kind, [[u1, y0, d1], [u1, y0, d0], [u1, y1, d0], [u1, y1, d1]], c, scale);
        face(kind, [[u0, y1, d1], [u1, y1, d1], [u1, y1, d0], [u0, y1, d0]], c, scale); face(kind, [[u0, y0, d0], [u1, y0, d0], [u1, y0, d1], [u0, y0, d1]], c, scale);
      };
      const wall = (u0, u1, y0, y1, hole) => { // stone from u0 to u1, with an opening
        const o = [[u0, y0], [u1, y0], [u1, y1], [u0, y1]].map((q) => new T.Vector2(...q)), k = hole ? hole.map((q) => new T.Vector2(...q)) : null, all = k ? [...o, ...k] : o;
        for (const t of T.ShapeUtils.triangulateShape(o, k ? [k] : [])) { const s = t.map((i) => all[i]); if ((s[1].x - s[0].x) * (s[2].y - s[0].y) - (s[2].x - s[0].x) * (s[1].y - s[0].y) < 0) s.reverse(); put('wall', s.map((q) => V(q.x, q.y, 0)), [nx, 0, nz], tone, s.map((q) => [(q.x + slip) / 3, (q.y - h.lo) / 3])); }
      };
      const covered = (u, y) => { const q = V(u, y, .45); return near.some((o) => o !== h && o.y + o.para > y - .8 && hypot(o.cx - q[0], o.cz - q[2]) < o.r + 1 && inside(o.p, q[0], q[2])); };
      const land = (u) => { const q = V(u, 0, .3); return G.at(q[0], q[2]); };
      if (len < 2.2 || high < 2.4) { wall(0, len, h.lo - 1, top); return; }
      const fine = off((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) < FINE, lane = fine && market && laneAt(V(len / 2, 0, 1.6));
      const cols = max(1, floor(len / (2.7 + r() * .9) + .3)), cw = len / cols, floors = max(1, floor((high - h.para) / 3.15 + .25)), fh = (high - h.para) / floors;
      wall(0, len, h.lo - 1, h.lo); if (h.para) wall(0, len, top - h.para, top);
      for (let f = 0; f < floors; f++) for (let c = 0; c < cols; c++) {
        const u0 = c * cw, y0 = h.lo + f * fh, mid = u0 + cw / 2, g = land(mid), k = [r(), r(), r(), r(), r()];
        const door = !lane && f === 0 && k[0] < .3 && g - y0 < .75, wx = door ? .48 : min(.42 + .16 * k[1], cw * .34), wy = door ? 1.05 : .6 + .14 * k[1], my = door ? g + wy + .06 : y0 + fh * .5 + .12;
        if (fine) {
          if (!door) { const low = min(land(u0 + .1), g, land(u0 + cw - .1)) - .3; if (low + .75 > h.lo - .5 && f === 0 && !lane) box('wall', u0, u0 + cw, low, max(g, land(u0 + .1), land(u0 + cw - .1)) + .30, 0, .06, tone.map((q) => q * .92), 1 / 3); }
          if (f && belt) box('plaster', u0, u0 + cw, y0 - .10, y0 + .05, 0, .07, pale, .5);
          if (f === 1 && wires && !covered(mid, y0 - .3)) box('metal', u0, u0 + cw, y0 - .215 + .01 * (c % 2), y0 - .195 + .01 * (c % 2), 0, .025, [.05, .05, .05]);
        }
        if (k[2] > .86 || lane && f === 0 || covered(mid, my) || !door && my - wy < g + .7 || my + wy + .35 > y0 + fh) { wall(u0, u0 + cw, y0, y0 + fh); continue; }
        const l = mid - wx, R = mid + wx, b = max(y0 + .02, my - wy), t = my + wy, bow = arched ? wx * .62 : 0, spring = t - bow, hole = [[l, b], [R, b]], IN = .24;
        if (bow) for (let i = 0; i <= 10; i++) { const w = i / 10 * PI; hole.push([mid + wx * cos(w), spring + bow * sin(w)]); } else hole.push([R, t], [l, t]);
        wall(u0, u0 + cw, y0, y0 + fh, hole);
        // the thickness of the wall, and a frame of dressed stone standing two fingers out of it
        const grow = .15, outer = hole.map(([u, y], i) => i < 2 ? [u + (i ? grow : -grow), y] : bow ? [mid + (u - mid) * (wx + grow) / wx, spring + (y - spring) * (bow + grow) / bow] : [u + (u > mid ? grow : -grow), y + grow]);
        for (let i = 0; i < hole.length; i++) {
          const p = hole[i], q = hole[(i + 1) % hole.length], P = outer[i], Q = outer[(i + 1) % hole.length];
          face('plaster', [[p[0], p[1], .03], [q[0], q[1], .03], [q[0], q[1], -IN], [p[0], p[1], -IN]], pale, .5);
          if (i > 0 && fine) { face('plaster', [[p[0], p[1], .03], [P[0], P[1], .03], [Q[0], Q[1], .03], [q[0], q[1], .03]], pale, .5); face('plaster', [[P[0], P[1], .03], [P[0], P[1], 0], [Q[0], Q[1], 0], [Q[0], Q[1], .03]], pale, .5); }
        }
        if (fine) dress({door, l, R, b, t, g, f, mid, wx, cw, u0, y0, bow, pale, box, V, covered});
        if (door) { const p = V(mid, g, .75); sills.push([p[0], p[2], Math.atan2(nx, nz)]); }
        if (door) { doors++; box('plaster', l - .22, R + .22, g - .5, b, 0, .34, pale, .5); }
        else { windows++; box('plaster', l - .2, R + .2, b - .09, b, -.02, .11, pale, .5); }
        // what closes it: a door, shutters with slats, or panes in a wooden frame
        const D = -IN + .03, fill = (kind, d, c, s) => { const o = hole.map((q) => new T.Vector2(...q)); for (const q of T.ShapeUtils.triangulateShape(o, [])) { const p = q.map((i) => o[i]); if ((p[1].x - p[0].x) * (p[2].y - p[0].y) - (p[2].x - p[0].x) * (p[1].y - p[0].y) < 0) p.reverse(); put(kind, p.map((z) => V(z.x, z.y, d)), [nx, 0, nz], c, p.map((z) => [z.x * s, z.y * s])); } };
        if (door) { fill('wood', D, paint.map((q) => q * 1.9), .7); for (const s of [-1, 1]) for (const [p, q] of [[b + .15, my - .1], [my + .05, spring - .06]]) box('wood', mid + (s < 0 ? -wx + .1 : .05), mid + (s < 0 ? -.05 : wx - .1), p, q, D, D + .025, paint.map((z) => z * 2.2), .7); box('metal', mid + .1, mid + .13, my - .12, my + .04, D, D + .07, [.5, .42, .28]); }
        else if (k[3] < .36 && !fine) fill('wood', D, paint.map((q) => q * 1.3), .7);
        else if (k[3] < .36) { fill('wood', D - .02, paint, .7); for (const s of [-1, 1]) { const u = s < 0 ? l + .02 : mid + .01, w = wx - .03; box('wood', u, u + .05, b, spring, D, D + .035, paint.map((q) => q * 1.7), .7); box('wood', u + w - .05, u + w, b, spring, D, D + .035, paint.map((q) => q * 1.7), .7); for (let y = b + .04; y < spring - .04; y += .075) face('wood', [[u + .05, y, D + .034], [u + w - .05, y, D + .034], [u + w - .05, y + .07, D + .004], [u + .05, y + .07, D + .004]], paint.map((q) => q * 1.5), .7); } }
        else { fill('glass', D, [.02, .025, .03], 1); const c = k[4] < .6 ? [.72, .70, .64] : paint.map((q) => q * 1.6); for (const [p, q] of [[l, l + .05], [mid - .025, mid + .025], [R - .05, R]]) box('wood', p, q, b, spring + (p === mid - .025 ? bow : 0), D, D + .04, c, .7); for (const y of [b, spring - .05]) box('wood', l, R, y, y + .05, D, D + .04, c, .7);
          if (fine && k[1] < .55) { // a curtain, drawn to one side or across the top, with its folds
            const side = k[1] < .3 ? 0 : 1, a = side ? mid - .02 : l + .04, e = side ? R - .04 : mid + .02, cream = [.90, .86, .76];
            box('plain', a, e, b + .03, spring - .02, D + .012, D + .03, cream);
            for (let u = a + .05; u < e - .03; u += .09) box('plain', u, u + .028, b + .03, spring - .02, D + .03, D + .04, cream.map((q) => q * .82));
          }
          if (k[4] > .55 && fine) { for (let u = l + .07; u < R; u += .125) box('metal', u - .008, u + .008, b, spring + (bow ? bow * Math.sqrt(max(0, 1 - ((u - mid) / wx) ** 2)) : 0), -.06, -.044, [.05, .05, .05]); for (const y of [b + .12, my, spring - .08]) box('metal', l, R, y - .01, y + .01, -.062, -.05, [.05, .05, .05]); } }
      }
      if (fine && h.para) box('plaster', -.06, len + .06, top - .03, top + .09, -.24, .09, pale, .5); // the stones that close the wall on top
      if (fine) corners({len, cols, cw, box, V, covered, land, fh, lo: h.lo, floors, tone});
      if (lane) shops({len, V, land, covered, lo: h.lo, box, face, lane});
      else if (fine && !course) foot({len, V, land, covered, lo: h.lo, box, tone, cols, cw, high});
      // a rain pipe at some corners
      if (e % 3 === 0 && len > 4 && !covered(.35, h.lo + 1.5)) for (let i = 0; i < 6; i++) { const w = i * PI / 3, q = w + PI / 3, R = .045, F = (z) => [.35 + R * cos(z), .07 + R * sin(z)], [p, s] = [F(w), F(q)]; face('metal', [[p[0], h.lo - .5, p[1]], [p[0], top - .1, p[1]], [s[0], top - .1, s[1]], [s[0], h.lo - .5, s[1]]], [.34, .33, .30]); }
    });
  });

  if (!course) { // lids in the paving: round iron ones over the sewer along the alleys, small square ones over the water meters
    const r = rnd(4711), lids = [];
    for (const [x, z] of L.streets) {
      if (hypot(x - cx, z - cz) > 62 || lids.some((q) => hypot(q[0] - x, q[1] - z) < 11) || near.some((h) => inside(h.p, x, z) || polyIn(h.p, x, z) < .7)) continue;
      const y = G.at(x, z), round_ = r() < .7; lids.push([x, z]);
      if (round_) {
        const ring = (a, b, c, h) => { for (let i = 0; i < 24; i++) { const f = i / 24 * 2 * PI, g = (i + 1) / 24 * 2 * PI, P = [[a, f], [b, g], [b, f], [a, f], [a, g], [b, g]]; for (const [R, t] of P) { const X = x + Math.cos(t) * R, Z = z + Math.sin(t) * R; soup.metal.push(X, G.at(X, Z) + h, Z, 0, 1, 0, X, Z, ...c, 0, 0, 0); } } };
        ring(.33, .40, [.20, .19, .17], .006); ring(.315, .33, [.02, .02, .02], .005); ring(0, .315, [.13, .12, .11], .007);
        for (let i = -4; i <= 4; i++) for (let j = -4; j <= 4; j++) if (hypot(i, j) < 4.3 && (i || j)) flat('metal', x + i * .062, G.at(x + i * .062, z + j * .062), z + j * .062, (i + j) % 2 ? .785 : -.785, .046, .017, [.24, .22, .20], .011);
      } else { const a = r() * .3; flat('metal', x, y, z, a, .46, .46, [.03, .03, .03], .006); flat('metal', x, y, z, a, .42, .42, [.26, .25, .23], .009); flat('metal', x + .12, y, z, a, .07, .03, [.03, .03, .03], .011); }
    }
    roll.lids = lids.length;
    // planters of stone in the wide places, with a bush and herbs: a seat for people and for cats
    const tubs = [], face = (kind, P, no, c) => { for (const k of [0, 1, 2, 0, 2, 3]) soup[kind].push(...P[k], ...no, ...(no[1] ? [P[k][0] * .5, P[k][2] * .5] : [(P[k][0] * no[2] - P[k][2] * no[0]) * .5, P[k][1] * .5]), ...c, 0, 0, 0); };
    const block = (kind, x, z, y0, y1, a, w, d, c) => { const u = [Math.cos(a), Math.sin(a)], v = [-u[1], u[0]], q = (i, j, y) => [x + u[0] * i * w / 2 + v[0] * j * d / 2, y, z + u[1] * i * w / 2 + v[1] * j * d / 2];
      face(kind, [q(-1, -1, y1), q(-1, 1, y1), q(1, 1, y1), q(1, -1, y1)], [0, 1, 0], c);
      for (const [i, j, I2, J2, n] of [[-1, 1, 1, 1, v], [1, -1, -1, -1, v.map((k) => -k)], [1, 1, 1, -1, u], [-1, -1, -1, 1, u.map((k) => -k)]]) face(kind, [q(i, j, y0), q(I2, J2, y0), q(I2, J2, y1), q(i, j, y1)], [n[0], 0, n[1]], c); };
    for (let k = 0; k < 6000 && tubs.length < 12; k++) {
      const x = cx + (r() - .5) * 110, z = cz + (r() - .5) * 110, h = near.reduce((m, h) => min(m, inside(h.p, x, z) ? 0 : polyIn(h.p, x, z)), 9);
      if (hypot(x - cx, z - cz) > 56 || h < 2.3 || h > 4.5 || onWay(x, z, 1.5) || hypot(x - cx + 4, z - cz - 6) < 6 || tubs.some((q) => hypot(q[0] - x, q[1] - z) < 11) || stands.some((q) => hypot(q[0] - x, q[2] - z) < 2) || L.fx.some((f) => hypot(f.x - x, f.z - z) < 2) || lids.some((q) => hypot(q[0] - x, q[1] - z) < 1.4)) continue;
      tubs.push([x, z]); q2 = r; const y = G.at(x, z), a = r() * 3, w = 1.15 + .35 * r(), stone = STONE[floor(r() * 6)].map((q) => q * .95);
      slabs.push([x, z, Math.cos(a), Math.sin(a), w / 2 + .05, w / 2 + .05, y + .44, y + .44]);
      block('ashlar', x, z, y - .4, y + .36, a, w, w, stone); block('plaster', x, z, y + .36, y + .44, a, w + .1, w + .1, stone.map((q) => min(1, q * 1.08))); block('plain', x, z, y + .3, y + .446, a, w - .28, w - .28, SOIL);
      const V = (u, yy, d) => [x + u, yy, z + d]; bush(V, 0, y + .43, 0, .95 + .35 * r(), .36, r, BLOOM[floor(r() * 4)]); bush(V, 0, y + .55, 0, .8, .3, r, null);
      for (let i = 0; i < 6; i++) { const f = i * 1.05 + r(); bush(V, Math.cos(f) * w * .28, y + .43, Math.sin(f) * w * .28, .25 + .15 * r(), .15, r, r() < .5 ? BLOOM[floor(r() * 5)] : null); }
    }
    roll.tubs = tubs.length;
  }

  const things = [];
  const thing = (name, list, back = I) => { // list: [[geometry, matrix, kind, tint], ...]
    const kept = {...soup}, kinds = [...new Set(list.map((q) => q[2]))];
    for (const k of kinds) soup[k] = [];
    for (const [g, m, k, tint, more] of list) add(k, g, new T.Matrix4().multiplyMatrices(back, m), {tint, ...more});
    for (const k of kinds) { things.push([`${k}.${name}`, Buffer.from(new Float32Array(soup[k]).buffer).toString('base64')]); soup[k] = kept[k]; }
  };
  const pom = S.kinds.pom.parts.map(([g, m]) => [g, I, 'plain', [.5, .03, .035]]);
  thing('pom', pom); thing('golden', pom.map(([g, m]) => [g, m, 'metal', [1, .62, .2]]));
  const pack = (json) => ({things, soup: IDS.map((k) => [k, Buffer.from(new Float32Array(soup[k]).buffer).toString('base64')]), json: {sun: [-.573, .454, .683], windows, doors, dressed: roll, near: near.length, told: [...told, ['walls', count()]], ...json}});
  const partsOf = (root, skip) => { const l = []; root.updateMatrixWorld(true); root.traverse((q) => { for (let p = q; p && p !== root; p = p.parent) if (p === skip) return; if (q.isMesh) l.push([q.geometry, q.matrixWorld, kindOf(q.material), [1, 1, 1]]); }); return l; };
  if (course) {
    for (const f of ropes.slice(0, 1)) { f.b.rotation.set(0, 0, 0); thing('basket', partsOf(f.b, f.wh), new T.Matrix4().makeTranslation(-f.b.position.x, -f.b.position.y, -f.b.position.z)); f.wh.rotation.set(0, 0, 0); thing('wheel', partsOf(f.wh), new T.Matrix4().makeTranslation(-f.b.position.x, -f.b.position.y, -f.b.position.z)); }
    awnings.forEach((f, i) => thing('awning' + i, [[f.c.m.geometry, I, 'cloth', [1, 1, 1], {tile: tileOf(f.c.m.material)}]], new T.Matrix4().makeTranslation(-f.p.x, -f.p.y, -f.p.z)));
    for (const f of cars) { const n = L.trains.indexOf(f.car.train); f.m.updateMatrixWorld(true); thing(`car${n}.${f.car.train.cars.indexOf(f.car)}`, partsOf(f.m), f.m.matrixWorld.clone().invert()); } // with all that rides on its roof
    const {LEVELS} = await import('./world.js');
    return pack({herds, ponds, map: LEVELS[__game.lev].of ?? __game.lev, lamps: W.evening?.lamps.map((o) => [o.x, o.y, o.z, o.power].map((v) => +v.toFixed(2))), way: way.map((p) => p.map((v) => +v.toFixed(2))), sheet: sheet.map((c) => c.toDataURL('image/png'))});
  }
  const inBounds = (x, z, grow = 0) => !bounds || x > bounds[0] - grow && x < bounds[1] + grow && z > bounds[2] - grow && z < bounds[3] + grow;
  const houses = L.houses.filter((h) => bounds ? inBounds(h.cx, h.cz, 4) : hypot(h.cx - cx, h.cz - cz) - h.r < 80).map((h) => ({p: h.p, y: h.y, para: h.para, tris: h.tris || []}));
  if (bounds) { // every other house inside the bounds too, read back from its painted walls, so the cat bumps into it and can climb it
    const seen = new Set(houses.map((h) => { const c = [0, 1].map((k) => h.p.reduce((s, q) => s + q[k], 0) / h.p.length); return round(c[0]) + ',' + round(c[1]); }));
    for (const h of housesOf(W.g)) if (inBounds(h.cx, h.cz, 4) && !seen.has(round(h.cx) + ',' + round(h.cz))) houses.push({p: h.p, y: h.y, para: h.para, tris: []});
  }
  const solids = L.fx.filter((f) => f.t === 'solid' && (bounds ? inBounds(f.x, f.z) : hypot(f.x - cx, f.z - cz) < 75)).map((f) => [f.x, f.y, f.z, f.r])
    .concat(stands.filter(([x, , z]) => bounds ? inBounds(x, z) : hypot(x - cx, z - cz) < 75));
  const boxes = L.boxes.filter((b) => bounds ? inBounds(b.cx, b.cz) : hypot(b.cx - cx, b.cz - cz) < 75).map((b) => ({p: b.p, y: b.y, para: 0, tris: []}));
  // ---- what lives in it. Every thing is made of parts, one for each material, and stands around its own zero
  const REACH = 43;
  const inReach = (x, z, far = REACH) => hypot(x - cx, z - cz) < far, rock = L.fx.filter((f) => f.t === 'solid');
  const spots = W.antics.spots.filter((o) => inReach(o.x, o.z)).map((o, i) => {
    o.m.updateMatrixWorld(true);
    const back = o.m.matrixWorld.clone().invert();
    thing('spot' + i, partsOf(o.m, o.pot), back);
    if (o.pot) thing('pot' + i, partsOf(o.pot), o.pot.matrixWorld.clone().invert());
    return {kind: o.kind, at: [o.x, o.y, o.z], yaw: o.yaw, size: o.size};
  });
  // flat roofs with room in the middle, the lowest first
  const seeded = (n) => { let a = n; return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }, any = seeded(77);
  const roofs = L.houses.filter((h) => !h.tris && inReach(h.cx, h.cz, REACH - 3) && h.y - h.lo < 13).map((h) => {
    let best = null, most = .9;
    for (let i = 0; i < 300; i++) { const x = h.cx + (any() - .5) * h.r * 2, z = h.cz + (any() - .5) * h.r * 2; if (!inside(h.p, x, z)) continue; const d = min(polyIn(h.p, x, z), ...rock.filter((f) => abs(f.y - h.y) < 2.5).map((f) => hypot(f.x - x, f.z - z) - f.r)); if (d > most) { most = d; best = [x, h.y, z]; } }
    return best && {at: best, high: h.y - h.lo, room: most};
  }).filter(Boolean).sort((p, q) => p.high - q.high);
  const streets = L.streets.filter(([x, z]) => inReach(x, z)), start = [cx - 4, cz + 6], away = (p, q) => hypot(p[0] - q[0], p[2] - q[2]);
  const poms = L.items.filter((o) => o.t === 'pom' && inReach(o.x, o.z)).map((o) => [o.x, o.y, o.z]);
  roofs.forEach((q, i) => { if (i % 2 === 0 && !poms.some((p) => away(p, q.at) < 3)) for (let k = 0; k < 4; k++) poms.push([q.at[0] + cos(k * PI / 2) * min(1.1, q.room - .3), q.at[1] + .34, q.at[2] + sin(k * PI / 2) * min(1.1, q.room - .3)]); });
  const kittens = [];
  for (const q of roofs.filter((q) => q.high > 2.5)) if (kittens.length < 2 && kittens.every((o) => away(o, q.at) > 28) && away([start[0], 0, start[1]], q.at) > 12) kittens.push(q.at);
  const corner = [...streets].sort((p, q) => hypot(q[0] - start[0], q[1] - start[1]) - hypot(p[0] - start[0], p[1] - start[1])).find(([x, z]) => kittens.every((o) => hypot(o[0] - x, o[2] - z) > 15));
  kittens.push([corner[0], corner[2], corner[1]]);
  const golden = roofs.filter((q) => kittens.every((o) => away(o, q.at) > 6)).at(-1).at;
  const people = Array.from({length: 8}, () => ({size: +(.92 + any() * .12).toFixed(3)})); // their shapes: tools/people.py
  const life = {start: [start[0], G.at(...start), start[1]], poms, kittens, golden, spots, people};
  return {...pack({centre: [cx, cz], cy: G.at(cx, cz), way: path || [[cx, cz]], bounds: bounds || undefined,
    ground: groundRect || {x: cx - n0, z: cz - n0, n: size, h: heights}, houses, boxes, solids, lanterns: lanterns.filter(([x, , z]) => bounds ? inBounds(x, z) : hypot(x - cx, z - cz) < 75).map((q) => q.map((v) => +v.toFixed(3))), slabs: slabs.filter(([x, z]) => bounds ? inBounds(x, z) : hypot(x - cx, z - cz) < 75),
    doors: sills.filter(([x, z]) => bounds ? inBounds(x, z) : hypot(x - cx, z - cz) < 50),
    streets: L.streets.concat(market ? walks() : []).filter(([x, z]) => bounds ? inBounds(x, z) : hypot(x - cx, z - cz) < 60), guide: L.D.ground}), life};
}

// Its trees are grown by trees.py. The web game asks for a tree by its kind and puts it into its bins of triangles: here both know ours, with a normal at every point.
async function plant(trees) {
  window.__twigs = Object.fromEntries(['carob', 'olive'].map((k) => [k, trees[k + ',1,1'].cards.slice(0, 40).map((e) => e.slice(0, 4).map((p) => [p[4] - 8, p[5]]))])); // for the pots and the climbers of dress()
  const {parts, Bins} = await import('./world.js'), HIGH = {olive: 5, cypress: 8, carob: 7, pine: 7}, palm = parts.tree, add = Bins.prototype.add;
  parts.tree = (kind, seed = 1, h = 5, full = true) => { if (kind === 'palm') return palm(kind, seed, h, full); const k = kind === 'broad' ? seed % 2 ? 'carob' : 'pine' : kind; return {tree: trees[[k, (seed + 2) % 3 + 1, +!!full]], size: h / HIGH[k]}; };
  Bins.prototype.add = function (q, x = 0, y = 0, z = 0, yaw = 0, s = 1, tint = null) {
    if (!q.tree) return add.call(this, q, x, y, z, yaw, s, tint);
    const k = q.size * s, c = Math.cos(yaw), d = Math.sin(yaw), put = (o, p, n, u, v, shade) => { o.p.push(x + (p[0] * c + p[2] * d) * k, y + p[1] * k, z + (p[2] * c - p[0] * d) * k); o.n.push(n[0] * c + n[2] * d, n[1], n[2] * c - n[0] * d); o.u.push(u, v); o.c.push(shade, shade, shade); };
    const bark = this.bin('bark'), leaf = this.bin('leaf'), W = q.tree.wood, face = (o, f, i) => o.i.push(...[0, 1, 2, ...i > 3 ? [0, 2, 3] : []].map((e) => f + e));
    for (const f of q.tree.faces) { const ix = f.filter((i) => i >= 0), side = Math.abs(W[f[0]][3]) > Math.abs(W[f[0]][5]); face(bark, bark.p.length / 3, ix.length); for (const i of ix) put(bark, W[i], W[i].slice(3), W[i][side ? 2 : 0] * k / 1.1, W[i][1] * k / 1.1, .5); }
    for (const e of q.tree.cards) { face(leaf, leaf.p.length / 3, 4); for (const p of e.slice(0, 4)) put(leaf, p, e[4], p[4], p[5], p[3]); }
    return this;
  };
}

// The way from Nahlaot to the market, along the real streets: north out of the courtyards,
// over Agrippas Street, and in by Etz Hayim Street and Almond Lane to Mahane Yehuda Street. No step of it is in a house.
// Both stand in the city's own metres (x east, z south), on one map of its houses: it is one place.
const SEAM = [[100, 232], [97, 196], [97, 160], [98, 150], [97, 141], [77, 139], [79, 127], [77, 116], [52, 110], [43.5, 106.5], [29.5, 54.5], [28, 42], [24, 39.7], [13.6, 40.3], [1.7, 41], [-10.3, 41.7], [-22.5, 42.3], [-24, 11], [-27, -50]];
const BOUNDS = [-58, 150, -58, 280];   // west, east, north, south: the market, the seam, and Nahlaot
const MARKET = [-64, 64, -74, 118];    // the walls that face a street in here are shops

(async () => {
  const b = await chromium.launch(), p = await b.newPage({viewport: {width: 64, height: 64}});
  p.on('pageerror', (e) => console.log('ERR', e.stack || e));
  await p.addInitScript(`window.__place = ${COURSE ?? 12}`);
  await p.addInitScript(() => { window.__stay = window.__hold = window.__nodraw = 1; localStorage.setItem('goldroofs.1', JSON.stringify({v: 3, ctl: 2, done: {0: {t: 9, k: 0}}, taught: 2, mute: true, pace: 2, level: 0})); });
  const file = process.env.TREES || path.join(require('os').tmpdir(), 'trees.json');
  if (!fs.existsSync(file)) require('child_process').execFileSync('python3', [path.join(__dirname, 'trees.py'), file]);
  await p.goto(`http://localhost:${process.env.PORT || 8123}/`); await p.waitForFunction('window.__ready');
  if (COURSE !== null) await p.evaluate(require('./winding.js')); // the free roaming stands on the real houses alone
  await p.evaluate(plant, JSON.parse(fs.readFileSync(file, 'utf8')));
  await p.evaluate(() => { window.__game.begin(window.__place); }); await p.waitForFunction(() => window.__game.state === 'play' && __game.lev === window.__place, null, {timeout: 60000});
  const whole = COURSE === null && !process.env.ALONE;
  const lanes = whole ? await p.evaluate(async () => (await (await fetch('g/c0.json')).json()).names.map(([name, a]) => [name, a.reduce((o, v, i) => { if (i % 2) o.at(-1).push(v / 10); else o.push([v / 10]); return o; }, [])])) : null; // the market's streets, by their real names
  const r = await p.evaluate(gather, whole ? {cx: 100, cz: 232, path: SEAM, bounds: BOUNDS, market: {box: MARKET, lanes}} : {cx: 100, cz: 232});
  fs.mkdirSync(out, {recursive: true});
  const parts = [], bufs = []; let off = 0;
  for (const [k, d] of r.soup) { const q = Buffer.from(d, 'base64'); parts.push([k, off, q.length / 56]); off += q.length; bufs.push(q); console.log(k.padEnd(8), q.length / 56 / 3 | 0, 'triangles'); }
  const held = [], thing = []; let from = 0;
  for (const [k, d] of r.things) { const q = Buffer.from(d, 'base64'); held.push([k, from, q.length / 56]); from += q.length; thing.push(q); }
  fs.writeFileSync(path.join(out, 'things.bin'), Buffer.concat(thing)); fs.writeFileSync(path.join(out, 'life.json'), JSON.stringify({parts: held, ...r.life || {}}));
  console.log('things', held.map((q) => q[0] + ' ' + q[2] / 3).join(', ')); if (r.life) console.log(r.life.poms.length, 'pomegranates, kittens', r.life.kittens, 'golden', r.life.golden, 'spots', r.life.spots.map((o) => o.kind).join());
  fs.writeFileSync(path.join(out, 'raw.bin'), Buffer.concat(bufs));
  fs.writeFileSync(path.join(out, 'raw.json'), JSON.stringify({parts, ...r.json}));
  console.log(r.json.near, 'houses close by,', r.json.windows, 'windows,', r.json.doors, 'doors; sun', r.json.sun, JSON.stringify(r.json.dressed));
  console.log('triangles after each step:', r.json.told.map((q) => q.join(' ')).join(', '));
  await b.close();
})();
