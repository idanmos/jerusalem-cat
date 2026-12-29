// export.js : opens the web game's Nahlaot on the bench (see TASKS.md) and writes one piece of it as raw triangles: raw.bin + raw.json.
// The houses close by get real windows, doors and sills here; in the web game those are painted by a shader.
//   NODE_PATH=tools/bench:node_modules node ios/tools/export.js <folder>
const {chromium} = require('playwright'), fs = require('fs'), path = require('path');
const out = process.argv[2] || 'ios/build';

async function gather({cx, cz}) {
  const T = await import('./three.js'), {M} = await import('./gfx.js'), {lighter} = await import('./scatter.js'), {inside, polyIn} = await import('./city.js');
  const W = __game.W, L = W.L, G = L.ground, {hypot, max, min, floor, round, abs, PI, sin, cos} = Math;
  const NEAR = 54, MID = 200, FAR = 1500, lerp = (a, b, t) => a + (b - a) * t;
  const IDS = ['wall', 'facade', 'roof', 'tiles', 'ashlar', 'plaster', 'leaf', 'plain', 'prop', 'ground', 'hill', 'glass', 'metal', 'wood', 'bark'];
  const soup = Object.fromEntries(IDS.map((k) => [k, []])); // 14 numbers a point: place, normal, uv, colour, extra
  const names = new Map(Object.entries(M).map(([k, v]) => [v, k]));
  const kindOf = (m) => {
    m = m.twin ? Object.getPrototypeOf(m) : m;
    const n = names.get(m);
    if (n) return {block: 'ashlar', ashlar: 'ashlar', flag: 'ashlar', rock: 'ashlar', plaster: 'plaster', leaf: 'leaf', plain: 'plain', paint: 'plain', clay: 'plain', linen: 'plain', fruit2: 'plain', wood: 'wood', bronze: 'metal', rail: 'metal', gold: 'metal', prop: 'prop', bark: 'bark', ground: 'ground', hill: 'hill'}[n];
    const key = m.customProgramCacheKey?.() || '', pic = (m.map?.image?.src || '').split('/').pop();
    return key === 'facade' ? 'facade' : key === 'ground' ? 'ground' : pic === 'roof.webp' ? 'roof' : pic === 'rtile.webp' ? 'tiles' : key === 'plain0' ? 'plain' : null;
  };
  const near = L.houses.filter((h) => hypot(h.cx - cx, h.cz - cz) - h.r < NEAR);
  const ofNear = (x, z) => near.some((h) => hypot(h.cx - x, h.cz - z) < h.r + 1 && polyIn(h.p, x, z) < .06);
  const v = new T.Vector3, n = new T.Vector3, N3 = new T.Matrix3, I = new T.Matrix4;
  // copies a geometry, triangle by triangle
  const add = (kind, g, m, {tint = [1, 1, 1], far = 1e9, skip} = {}) => {
    const {position: P, normal: N, uv: U, color: C, wa: A} = g.attributes, ix = g.index?.array, count = ix ? ix.length : P.count, q = soup[kind];
    N3.getNormalMatrix(m);
    for (let i = 0; i < count; i += 3) {
      const t = [];
      for (let k = 0; k < 3; k++) {
        const j = ix ? ix[i + k] : i + k;
        v.fromBufferAttribute(P, j).applyMatrix4(m); n.fromBufferAttribute(N, j).applyMatrix3(N3).normalize();
        t.push([v.x, v.y, v.z, n.x, n.y, n.z, U ? U.getX(j) : 0, U ? U.getY(j) : 0, (C ? C.getX(j) : 1) * tint[0], (C ? C.getY(j) : 1) * tint[1], (C ? C.getZ(j) : 1) * tint[2], A ? A.getX(j) : 0, A ? A.getY(j) : 0, A ? A.getZ(j) : 0]);
      }
      const x = (t[0][0] + t[1][0] + t[2][0]) / 3, z = (t[0][2] + t[1][2] + t[2][2]) / 3;
      if (hypot(x - cx, z - cz) > far || skip?.(x, z, t)) continue;
      for (const p of t) q.push(...p);
    }
  };

  // ---- what the game has built
  for (const [root, far] of [[W.g, 400], [W.back, FAR]]) {
    root.updateMatrixWorld(true);
    root.traverse((o) => {
      if (!o.isMesh || o.isInstancedMesh || o.isSkinnedMesh || o.type !== 'Mesh') return;
      for (let q = o; q; q = q.parent) if (q.isBone || q.isSkinnedMesh) return;
      const kind = kindOf(o.material);
      if (!kind || names.get(o.material) === 'gold' && root === W.g) return;
      const reach = kind === 'hill' ? 6000 : kind === 'ground' ? 700 : root === W.back && kind === 'metal' ? 4500 : far;
      const skip = kind === 'facade' && root === W.g ? (x, z, t) => t[0][12] > .6 && ofNear(x, z) : kind === 'ground' ? (x, z) => max(abs(x - cx), abs(z - cz)) < 63 : null;
      add(kind, o.geometry, o.matrixWorld, {far: reach, skip});
    });
  }
  const S = L.scatter, at = new T.Matrix4;
  for (const [name, k] of Object.entries(S.kinds)) {
    if (['pom', 'apple'].includes(name)) continue;
    const light = k.parts.map(([g, m]) => [lighter(g, 10), m]);
    k.at.forEach((e, i) => {
      const d = hypot(e[12] - cx, e[14] - cz), c = new T.Color(k.tints[i]);
      if (d > (k.plain ? 170 : 70)) return;
      for (const [g, m] of d < 24 ? k.parts : d < 60 || !k.plain ? light : k.plain) { const mat = typeof m === 'string' ? M[m] : m; add(kindOf(mat), g, at.fromArray(e), {tint: [c.r, c.g, c.b]}); }
    });
  }
  for (const o of S.groves) o.at.forEach((e, i) => {
    if (hypot(e[12] - cx, e[14] - cz) > (o.colors ? 120 : o.meshes.some((m) => kindOf(m.material) === 'leaf') ? MID : 150)) return;
    for (const m of o.meshes) add(kindOf(m.material), m.geometry, at.fromArray(e), {tint: o.colors ? o.colors[i] : [1, 1, 1]});
  });

  // ---- the ground close by, on a net of one metre; the cat walks on the same heights
  const n0 = 64, size = n0 * 2 + 1, heights = [];
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) heights.push(+G.at(cx - n0 + i, cz - n0 + j).toFixed(3));
  const H = (i, j) => heights[min(size - 1, max(0, j)) * size + min(size - 1, max(0, i))];
  const point = (i, j) => { const a = H(i - 1, j) - H(i + 1, j), b = H(i, j - 1) - H(i, j + 1), l = hypot(a, 2, b); return [cx - n0 + i, H(i, j), cz - n0 + j, a / l, 2 / l, b / l, 0, 0, 1, 1, 1, 0, 0, 0]; };
  for (let j = 0; j < size - 1; j++) for (let i = 0; i < size - 1; i++) { const [a, b, c, d] = [point(i, j), point(i, j + 1), point(i + 1, j + 1), point(i + 1, j)]; soup.ground.push(...a, ...b, ...c, ...a, ...c, ...d); }

  // ---- walls with real openings
  const rnd = (s) => () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const PAINT = [[.12, .22, .27], [.10, .19, .15], [.25, .17, .10], [.33, .31, .27], [.09, .17, .24]], STONE = [[.93, .82, .64], [.87, .76, .55], [.96, .88, .74], [.83, .70, .48], [.90, .78, .61], [.78, .67, .47]];
  let windows = 0, doors = 0;
  near.forEach((h, id) => {
    const r = rnd(id * 977 + round(h.cx * 10)), tone = STONE[floor(r() * 6)].map((q) => q * (.86 + .16 * r())), arched = r() < .42, paint = PAINT[floor(r() * PAINT.length)], pale = tone.map((q) => min(1, q * 1.06 + .03));
    const top = (h.tris ? min(...h.tris.flat().map((q) => q[1])) : h.y > h.lo + 20 ? h.y - 9 : h.y) + h.para, high = top - h.lo;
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
      const fine = hypot((a[0] + b[0]) / 2 - cx, (a[1] + b[1]) / 2 - cz) < 40;
      const cols = max(1, floor(len / (2.7 + r() * .9) + .3)), cw = len / cols, floors = max(1, floor((high - h.para) / 3.15 + .25)), fh = (high - h.para) / floors;
      wall(0, len, h.lo - 1, h.lo); if (h.para) wall(0, len, top - h.para, top);
      for (let f = 0; f < floors; f++) for (let c = 0; c < cols; c++) {
        const u0 = c * cw, y0 = h.lo + f * fh, mid = u0 + cw / 2, g = land(mid), k = [r(), r(), r(), r(), r()];
        const door = f === 0 && k[0] < .3 && g - y0 < .75, wx = door ? .48 : min(.42 + .16 * k[1], cw * .34), wy = door ? 1.05 : .6 + .14 * k[1], my = door ? g + wy + .06 : y0 + fh * .5 + .12;
        if (k[2] > .86 || covered(mid, my) || !door && my - wy < g + .7 || my + wy + .35 > y0 + fh) { wall(u0, u0 + cw, y0, y0 + fh); continue; }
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
        if (door) { doors++; box('plaster', l - .22, R + .22, g - .5, b, 0, .34, pale, .5); }
        else { windows++; box('plaster', l - .2, R + .2, b - .09, b, -.02, .11, pale, .5); }
        // what closes it: a door, shutters with slats, or panes in a wooden frame
        const D = -IN + .03, fill = (kind, d, c, s) => { const o = hole.map((q) => new T.Vector2(...q)); for (const q of T.ShapeUtils.triangulateShape(o, [])) { const p = q.map((i) => o[i]); if ((p[1].x - p[0].x) * (p[2].y - p[0].y) - (p[2].x - p[0].x) * (p[1].y - p[0].y) < 0) p.reverse(); put(kind, p.map((z) => V(z.x, z.y, d)), [nx, 0, nz], c, p.map((z) => [z.x * s, z.y * s])); } };
        if (door) { fill('wood', D, paint.map((q) => q * 1.9), .7); for (const s of [-1, 1]) for (const [p, q] of [[b + .15, my - .1], [my + .05, spring - .06]]) box('wood', mid + (s < 0 ? -wx + .1 : .05), mid + (s < 0 ? -.05 : wx - .1), p, q, D, D + .025, paint.map((z) => z * 2.2), .7); box('metal', mid + .1, mid + .13, my - .12, my + .04, D, D + .07, [.5, .42, .28]); }
        else if (k[3] < .36 && !fine) fill('wood', D, paint.map((q) => q * 1.3), .7);
        else if (k[3] < .36) { fill('wood', D - .02, paint, .7); for (const s of [-1, 1]) { const u = s < 0 ? l + .02 : mid + .01, w = wx - .03; box('wood', u, u + .05, b, spring, D, D + .035, paint.map((q) => q * 1.7), .7); box('wood', u + w - .05, u + w, b, spring, D, D + .035, paint.map((q) => q * 1.7), .7); for (let y = b + .04; y < spring - .04; y += .075) face('wood', [[u + .05, y, D + .034], [u + w - .05, y, D + .034], [u + w - .05, y + .07, D + .004], [u + .05, y + .07, D + .004]], paint.map((q) => q * 1.5), .7); } }
        else { fill('glass', D, [.02, .025, .03], 1); const c = k[4] < .6 ? [.72, .70, .64] : paint.map((q) => q * 1.6); for (const [p, q] of [[l, l + .05], [mid - .025, mid + .025], [R - .05, R]]) box('wood', p, q, b, spring + (p === mid - .025 ? bow : 0), D, D + .04, c, .7); for (const y of [b, spring - .05]) box('wood', l, R, y, y + .05, D, D + .04, c, .7);
          if (k[4] > .55 && fine) { for (let u = l + .07; u < R; u += .125) box('metal', u - .008, u + .008, b, spring + (bow ? bow * Math.sqrt(max(0, 1 - ((u - mid) / wx) ** 2)) : 0), -.06, -.044, [.05, .05, .05]); for (const y of [b + .12, my, spring - .08]) box('metal', l, R, y - .01, y + .01, -.062, -.05, [.05, .05, .05]); } }
      }
      // a rain pipe at some corners
      if (e % 3 === 0 && len > 4 && !covered(.35, h.lo + 1.5)) for (let i = 0; i < 6; i++) { const w = i * PI / 3, q = w + PI / 3, R = .045, F = (z) => [.35 + R * cos(z), .07 + R * sin(z)], [p, s] = [F(w), F(q)]; face('metal', [[p[0], h.lo - .5, p[1]], [p[0], top - .1, p[1]], [s[0], top - .1, s[1]], [s[0], h.lo - .5, s[1]]], [.34, .33, .30]); }
    });
  });

  const houses = L.houses.filter((h) => hypot(h.cx - cx, h.cz - cz) - h.r < 80).map((h) => ({p: h.p, y: h.y, para: h.para, tris: h.tris || []}));
  const solids = L.fx.filter((f) => f.t === 'solid' && hypot(f.x - cx, f.z - cz) < 75).map((f) => [f.x, f.y, f.z, f.r]);
  const boxes = L.boxes.filter((b) => hypot(b.cx - cx, b.cz - cz) < 75).map((b) => ({p: b.p, y: b.y, para: 0, tris: []}));
  return {soup: IDS.map((k) => [k, Buffer.from(new Float32Array(soup[k]).buffer).toString('base64')]), json: {centre: [cx, cz], ground: {x: cx - n0, z: cz - n0, n: size, h: heights}, houses, boxes, solids, streets: L.streets.filter(([x, z]) => hypot(x - cx, z - cz) < 60), guide: L.D.ground, sun: [-.573, .454, .683], windows, doors, near: near.length}};
}

(async () => {
  const b = await chromium.launch(), p = await b.newPage({viewport: {width: 64, height: 64}});
  p.on('pageerror', (e) => console.log('ERR', e.stack || e));
  await p.addInitScript(() => { window.__stay = window.__hold = window.__nodraw = 1; localStorage.setItem('goldroofs.1', JSON.stringify({v: 3, ctl: 2, done: {0: {t: 9, k: 0}}, taught: 2, mute: true, pace: 2, level: 0})); });
  await p.goto('http://localhost:8123/'); await p.waitForFunction('window.__ready');
  await p.evaluate(() => { window.__game.begin(12); }); await p.waitForFunction(() => window.__game.state === 'play' && __game.lev === 12, null, {timeout: 60000});
  const r = await p.evaluate(gather, {cx: 100, cz: 232});
  fs.mkdirSync(out, {recursive: true});
  const parts = [], bufs = []; let off = 0;
  for (const [k, d] of r.soup) { const q = Buffer.from(d, 'base64'); parts.push([k, off, q.length / 56]); off += q.length; bufs.push(q); console.log(k.padEnd(8), q.length / 56 / 3 | 0, 'triangles'); }
  fs.writeFileSync(path.join(out, 'raw.bin'), Buffer.concat(bufs));
  fs.writeFileSync(path.join(out, 'raw.json'), JSON.stringify({parts, ...r.json}));
  console.log(r.json.near, 'houses close by,', r.json.windows, 'windows,', r.json.doors, 'doors; sun', r.json.sun);
  await b.close();
})();
