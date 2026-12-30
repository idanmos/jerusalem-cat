// export.js : opens a place of the web game on the bench (see "Making the data" in ios/README.md) and writes it as raw triangles: raw.bin + raw.json,
// and what moves or can be touched there, each around its own zero: things.bin + life.json.
// The houses close by get real windows, doors and sills here; in the web game those are painted by a shader.
//   NODE_PATH=tools/bench:node_modules node ios/tools/export.js <folder> [number of the course; without it, the free roaming in Nahlaot]
const {chromium} = require('playwright'), fs = require('fs'), path = require('path');
const out = process.argv[2] || 'ios/build', COURSE = process.argv[3] ? +process.argv[3] : null;

async function gather({cx, cz}) {
  const T = await import('./three.js'), {M} = await import('./gfx.js'), {lighter} = await import('./scatter.js'), {inside, polyIn} = await import('./city.js');
  const W = __game.W, L = W.L, G = L.ground, {hypot, max, min, floor, round, abs, PI, sin, cos} = Math;
  const lerp = (a, b, t) => a + (b - a) * t, course = !L.streets;
  // How far from the way each thing is still taken. The way is the course, or the middle of the place where the cat roams freely
  const {NEAR, FINE, MID, FULL, LIGHT, SMALL, WOODS, TOWN, FAR} = course ? {NEAR: 11, FINE: 6, MID: 110, FULL: 7, LIGHT: 45, SMALL: 45, WOODS: 110, TOWN: 260, FAR: 1500} : {NEAR: 54, FINE: 40, MID: 200, FULL: 24, LIGHT: 60, SMALL: 70, WOODS: 150, TOWN: 400, FAR: 1500};
  const way = [];
  if (course) for (let i = 1; i < L.route.length; i++) { const [a, b] = [L.route[i - 1], L.route[i]], n = Math.ceil(hypot(b[0] - a[0], b[2] - a[2]) / 4); for (let k = 0; k < n; k++) way.push([lerp(a[0], b[0], k / n), lerp(a[2], b[2], k / n), lerp(a[1], b[1], k / n)]); }
  else way.push([cx, cz]);
  const off = (x, z, y = 1e9) => { let d = 1e9; for (const p of way) { const e = (p[0] - x) ** 2 + (p[1] - z) ** 2 + max(0, (p[2] ?? -1e9) - y - 1) ** 2 * 4; if (e < d) d = e; } return Math.sqrt(d); }; // what lies deep under the way counts as further off
  const IDS = ['wall', 'facade', 'roof', 'tiles', 'ashlar', 'plaster', 'leaf', 'plain', 'prop', 'ground', 'hill', 'glass', 'metal', 'wood', 'bark', ...course ? ['cloth', 'sign'] : []];
  const soup = Object.fromEntries(IDS.map((k) => [k, []])); // 14 numbers a point: place, normal, uv, colour, extra
  const names = new Map(Object.entries(M).map(([k, v]) => [v, k]));
  const kindOf = (m) => {
    m = m.twin ? Object.getPrototypeOf(m) : m;
    const n = names.get(m);
    if (course && n === 'win') return 'glass';
    if (n) return {block: 'ashlar', ashlar: 'ashlar', flag: 'ashlar', rock: 'ashlar', plaster: 'plaster', leaf: 'leaf', plain: 'plain', paint: 'plain', clay: 'plain', linen: 'plain', fruit2: 'plain', wood: 'wood', bronze: 'metal', rail: 'metal', gold: 'metal', prop: 'prop', bark: 'bark', ground: 'ground', hill: 'hill'}[n];
    const key = m.customProgramCacheKey?.() || '', pic = (m.map?.image?.src || '').split('/').pop();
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
  const near = (L.houses || housesOf(W.g)).filter((h) => off(h.cx, h.cz) - h.r < NEAR);
  const ofNear = (x, z) => near.some((h) => hypot(h.cx - x, h.cz - z) < h.r + 1 && polyIn(h.p, x, z) < .06);
  const v = new T.Vector3, n = new T.Vector3, N3 = new T.Matrix3, I = new T.Matrix4;
  // copies a geometry, triangle by triangle
  const [gx, gz, gw] = L.D.ground;
  const add = (kind, g, m, {tint = [1, 1, 1], far = 1e9, skip, tile, hangs} = {}) => {
    const {position: P, normal: N, uv: U, color: C, wa: A} = g.attributes, ix = g.index?.array, count = ix ? ix.length : P.count, q = soup[kind];
    N3.getNormalMatrix(m);
    for (let i = 0; i < count; i += 3) {
      const t = [];
      for (let k = 0; k < 3; k++) {
        const j = ix ? ix[i + k] : i + k;
        v.fromBufferAttribute(P, j).applyMatrix4(m); n.fromBufferAttribute(N, j).applyMatrix3(N3).normalize();
        let a = U ? U.getX(j) : 0, b = U ? U.getY(j) : 0;
        const loose = hangs ? b : 0; // how far a point of a cloth is from where it hangs
        if (tile !== undefined) { a = (tile % 4 + .01 + .98 * a) / 4; b = (floor(tile / 4) + .99 - .98 * b) / 8; } // its own picture is one of 4 by 8 on one sheet
        if (course && kind === 'ground') { a = (v.x - gx) / gw; b = 1 - (v.z - gz) / gw; } // its place on the painted map
        t.push([v.x, v.y, v.z, n.x, n.y, n.z, a, b, (C ? C.getX(j) : 1) * tint[0], (C ? C.getY(j) : 1) * tint[1], (C ? C.getZ(j) : 1) * tint[2], A ? A.getX(j) : 0, A ? A.getY(j) : loose, A ? A.getZ(j) : 0]);
      }
      if (course && (kind === 'plaster' || kind === 'ashlar')) for (const p of t) { const l = p[8] * .3 + p[9] * .59 + p[10] * .11; (kind === 'plaster' ? [1.02, 1.1, 1.26] : [1.08, 1.01, .9]).forEach((k, i) => { p[8 + i] = min(1, lerp(p[8 + i], l * k * 1.12, kind === 'plaster' ? .85 : .5)); }); } // the warm light is here already, so the stone itself is paler than in the web game
      const x = (t[0][0] + t[1][0] + t[2][0]) / 3, z = (t[0][2] + t[1][2] + t[2][2]) / 3;
      if (off(x, z) > far || skip?.(x, z, t)) continue;
      for (const p of t) q.push(...p);
    }
  };

  const ropes = L.fx.filter((f) => f.t === 'line'), awnings = L.fx.filter((f) => f.t === 'awn'), sheet = [];
  const tileOf = (m) => { const c = m.map.image, i = sheet.indexOf(c); return i < 0 ? sheet.push(c) - 1 : i; };
  const loose = new Set(course ? [...ropes.map((f) => f.b), ...awnings.map((f) => f.c.m), ...W.npc.all.map((n) => n.body.g)] : W.antics.spots.map((o) => o.m)); // what moves, or what the cat plays with, is no part of the place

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
      const reach = kind === 'hill' ? 6000 : kind === 'ground' ? 700 : root === W.back && kind === 'metal' ? 4500 : far;
      const skip = kind === 'facade' && root === W.g ? (x, z, t) => t[0][12] > .6 && ofNear(x, z) : kind === 'ground' ? course ? null : (x, z) => max(abs(x - cx), abs(z - cz)) < 63 : null;
      add(kind, o.geometry, o.matrixWorld, {far: reach, skip});
    });
  }
  const S = L.scatter, at = new T.Matrix4, count = () => IDS.reduce((n, k) => n + soup[k].length / 42, 0), told = [['built', count()]];
  for (const [name, k] of Object.entries(S.kinds)) {
    if (['pom', 'apple'].includes(name)) continue;
    const light = k.parts.map(([g, m]) => [lighter(g, 10), m]), full = course ? k.parts.map(([g, m]) => [lighter(g, 30), m]) : k.parts; // the camera of a course is never close
    k.at.forEach((e, i) => {
      const d = off(e[12], e[14], e[13]), c = new T.Color(k.tints[i]);
      if (d > (k.plain ? WOODS + 20 : SMALL)) return;
      for (const [g, m] of d < FULL ? full : d < LIGHT || !k.plain ? light : k.plain) { const mat = typeof m === 'string' ? M[m] : m; add(kindOf(mat), g, at.fromArray(e), {tint: [c.r, c.g, c.b]}); }
    });
  }
  told.push(['small things', count()]);
  for (const o of S.groves) o.at.forEach((e, i) => {
    if (off(e[12], e[14]) > (o.colors ? WOODS - 30 : o.meshes.some((m) => kindOf(m.material) === 'leaf') ? MID : WOODS)) return;
    for (const m of o.meshes) add(kindOf(m.material), m.geometry, at.fromArray(e), {tint: o.colors ? o.colors[i] : [1, 1, 1]});
  });

  told.push(['trees and cars', count()]);
  // ---- the ground close by, on a net of one metre; the cat walks on the same heights
  const n0 = 64, size = n0 * 2 + 1, heights = [];
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) heights.push(+G.at(cx - n0 + i, cz - n0 + j).toFixed(3));
  const H = (i, j) => heights[min(size - 1, max(0, j)) * size + min(size - 1, max(0, i))];
  const point = (i, j) => { const a = H(i - 1, j) - H(i + 1, j), b = H(i, j - 1) - H(i, j + 1), l = hypot(a, 2, b); return [cx - n0 + i, H(i, j), cz - n0 + j, a / l, 2 / l, b / l, 0, 0, 1, 1, 1, 0, 0, 0]; };
  if (!course) for (let j = 0; j < size - 1; j++) for (let i = 0; i < size - 1; i++) { const [a, b, c, d] = [point(i, j), point(i, j + 1), point(i + 1, j + 1), point(i + 1, j)]; soup.ground.push(...a, ...b, ...c, ...a, ...c, ...d); }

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
      const fine = off((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) < FINE;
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

  const things = [];
  const thing = (name, list, back = I) => { // list: [[geometry, matrix, kind, tint], ...]
    const kept = {...soup}, kinds = [...new Set(list.map((q) => q[2]))];
    for (const k of kinds) soup[k] = [];
    for (const [g, m, k, tint, more] of list) add(k, g, new T.Matrix4().multiplyMatrices(back, m), {tint, ...more});
    for (const k of kinds) { things.push([`${k}.${name}`, Buffer.from(new Float32Array(soup[k]).buffer).toString('base64')]); soup[k] = kept[k]; }
  };
  const pom = S.kinds.pom.parts.map(([g, m]) => [g, I, 'plain', course ? [.5, .03, .035] : new T.Color(S.kinds.pom.tints[0]).toArray()]);
  thing('pom', pom); thing('golden', pom.map(([g, m]) => [g, m, 'metal', [1, .62, .2]]));
  const pack = (json) => ({things, soup: IDS.map((k) => [k, Buffer.from(new Float32Array(soup[k]).buffer).toString('base64')]), json: {sun: [-.573, .454, .683], windows, doors, near: near.length, told: [...told, ['walls', count()]], ...json}});
  const partsOf = (root, skip) => { const l = []; root.updateMatrixWorld(true); root.traverse((q) => { for (let p = q; p && p !== root; p = p.parent) if (p === skip) return; if (q.isMesh) l.push([q.geometry, q.matrixWorld, kindOf(q.material), [1, 1, 1]]); }); return l; };
  if (course) {
    for (const f of ropes.slice(0, 1)) { f.b.rotation.set(0, 0, 0); thing('basket', partsOf(f.b, f.wh), new T.Matrix4().makeTranslation(-f.b.position.x, -f.b.position.y, -f.b.position.z)); f.wh.rotation.set(0, 0, 0); thing('wheel', partsOf(f.wh), new T.Matrix4().makeTranslation(-f.b.position.x, -f.b.position.y, -f.b.position.z)); }
    awnings.forEach((f, i) => thing('awning' + i, [[f.c.m.geometry, I, 'cloth', [1, 1, 1], {tile: tileOf(f.c.m.material)}]], new T.Matrix4().makeTranslation(-f.p.x, -f.p.y, -f.p.z)));
    const {LEVELS} = await import('./world.js');
    return pack({map: LEVELS[__game.lev].of ?? __game.lev, way: way.map((p) => p.map((v) => +v.toFixed(2))), sheet: sheet.map((c) => c.toDataURL('image/png'))});
  }
  const houses = L.houses.filter((h) => hypot(h.cx - cx, h.cz - cz) - h.r < 80).map((h) => ({p: h.p, y: h.y, para: h.para, tris: h.tris || []}));
  const solids = L.fx.filter((f) => f.t === 'solid' && hypot(f.x - cx, f.z - cz) < 75).map((f) => [f.x, f.y, f.z, f.r]);
  const boxes = L.boxes.filter((b) => hypot(b.cx - cx, b.cz - cz) < 75).map((b) => ({p: b.p, y: b.y, para: 0, tris: []}));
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
  // people: the parts of the game's people, each in colours of their own. The limb goes along as the first texture number
  const {readModels} = await import('./world.js'), {bin} = await import('./cat.js'), P = readModels(await bin('people')), rgb = (h) => new T.Color(h).toArray(), pick = (l) => l[floor(any() * l.length)];
  const SKIN = [0xe8b894, 0xd9a27a, 0xc48a62, 0xa06c48, 0x6e4a34, 0xefc6a6], HAIR = [0x1c1512, 0x2c1f18, 0x4a3222, 0x77543a, 0x9a9490], TOP = [0xf2efe8, 0x3e6c94, 0x8f2f2c, 0x4a6b4c, 0xd8b45a, 0x2a2e36, 0xb9c4cc, 0xc97b5a, 0x5e4a72, 0x7fa3a0], LOW = [0x2a3550, 0x23262c, 0x6b5f4c, 0x8c8576, 0x3b4a63], EXTRA = [0x2f6b4a, 0xb2402f, 0x274a78, 0x1b1c20, 0xd9d3c4, 0x9a6a3a];
  const people = [];
  for (let i = 0; i < 8; i++) {
    const woman = i % 2 === 0, wear = ['person', woman ? 'long_hair' : 'short_hair'], skin = rgb(pick(SKIN)), top = rgb(TOP[(i * 3 + 1) % TOP.length]), sleeves = any() < .6;
    if (woman && any() < .5) wear.push('skirt');
    if (any() < .4) wear.push('shopping'); else if (any() < .4) wear.push('backpack');
    if (!woman && any() < .35) wear.push('kippa'); else if (any() < .25) wear.push('brim_hat');
    const paint = {skin, top, low: rgb(pick(LOW)), hair: rgb(pick(HAIR)), extra: rgb(pick(EXTRA)), shoe: [.035, .03, .028], fix: [1, 1, 1], sleeve: sleeves ? top : skin}, list = [];
    for (const w of wear) for (const [part, g0] of Object.entries(P[w])) { const [limb, colour] = part.split('_'), g = g0.clone(), n = g.attributes.position.count; g.setAttribute('uv', new T.BufferAttribute(new Float32Array(n * 2).fill(+limb), 2)); list.push([g, I, 'person', paint[colour]]); }
    soup.person = []; thing('body' + i, list);
    people.push({size: +(.92 + any() * .12).toFixed(3)});
  }
  const life = {start: [start[0], G.at(...start), start[1]], poms, kittens, golden, spots, people};
  return {...pack({centre: [cx, cz], way: [[cx, cz]], ground: {x: cx - n0, z: cz - n0, n: size, h: heights}, houses, boxes, solids, streets: L.streets.filter(([x, z]) => hypot(x - cx, z - cz) < 60), guide: L.D.ground}), life};
}

(async () => {
  const b = await chromium.launch(), p = await b.newPage({viewport: {width: 64, height: 64}});
  p.on('pageerror', (e) => console.log('ERR', e.stack || e));
  await p.addInitScript(`window.__place = ${COURSE ?? 12}`);
  await p.addInitScript(() => { window.__stay = window.__hold = window.__nodraw = 1; localStorage.setItem('goldroofs.1', JSON.stringify({v: 3, ctl: 2, done: {0: {t: 9, k: 0}}, taught: 2, mute: true, pace: 2, level: 0})); });
  await p.goto('http://localhost:8123/'); await p.waitForFunction('window.__ready');
  await p.evaluate(() => { window.__game.begin(window.__place); }); await p.waitForFunction(() => window.__game.state === 'play' && __game.lev === window.__place, null, {timeout: 60000});
  const r = await p.evaluate(gather, {cx: 100, cz: 232});
  fs.mkdirSync(out, {recursive: true});
  const parts = [], bufs = []; let off = 0;
  for (const [k, d] of r.soup) { const q = Buffer.from(d, 'base64'); parts.push([k, off, q.length / 56]); off += q.length; bufs.push(q); console.log(k.padEnd(8), q.length / 56 / 3 | 0, 'triangles'); }
  const held = [], thing = []; let from = 0;
  for (const [k, d] of r.things) { const q = Buffer.from(d, 'base64'); held.push([k, from, q.length / 56]); from += q.length; thing.push(q); }
  fs.writeFileSync(path.join(out, 'things.bin'), Buffer.concat(thing)); fs.writeFileSync(path.join(out, 'life.json'), JSON.stringify({parts: held, ...r.life || {}}));
  console.log('things', held.map((q) => q[0] + ' ' + q[2] / 3).join(', ')); if (r.life) console.log(r.life.poms.length, 'pomegranates, kittens', r.life.kittens, 'golden', r.life.golden, 'spots', r.life.spots.map((o) => o.kind).join());
  fs.writeFileSync(path.join(out, 'raw.bin'), Buffer.concat(bufs));
  fs.writeFileSync(path.join(out, 'raw.json'), JSON.stringify({parts, ...r.json}));
  console.log(r.json.near, 'houses close by,', r.json.windows, 'windows,', r.json.doors, 'doors; sun', r.json.sun);
  console.log('triangles after each step:', r.json.told.map((q) => q.join(' ')).join(', '));
  await b.close();
})();
