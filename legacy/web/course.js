// The course: the ground plan of the way, as four-cornered pieces. The cat is held inside it, so it cannot stray far from the way.
const {hypot, min, max} = Math, EDGE = .15;
const wide = (q) => (q.kind === 'tramp' ? q.hx + 1 : q.hx - EDGE); // a bounce needs some room

// one piece per platform, one between each two of them, one towards a roof at the side, and a lane along every train
export function course(b) {
  const pieces = [], at = (q, lx, lz) => [q.x + lx * q.c + lz * q.s, q.z - lx * q.s + lz * q.c];
  const add = (...p) => { let [x, z] = [0, 1].map((k) => (p[0][k] + p[1][k] + p[2][k] + p[3][k]) / 4); pieces.push({p, x, z, r: max(...p.map((q) => hypot(q[0] - x, q[1] - z)))}); };
  const box = (q, x0, x1, z0, z1) => add(at(q, x0, z0), at(q, x1, z0), at(q, x1, z1), at(q, x0, z1));
  let last = null, home = null;
  for (const q of b.plats) {
    if (q.train || q.kind === 'crate' || q.kind === 'dome' || q.kind === 'deck') continue;
    const w = wide(q);
    if (q.side) { const d = (q.x - last.x) * last.c - (q.z - last.z) * last.s, z = (q.x - last.x) * last.s + (q.z - last.z) * last.c; box(last, min(0, d), max(0, d), z - 3, z + 3); box(q, -w, w, -q.hz + EDGE, q.hz - EDGE); continue; }
    if (last) { const v = wide(last); add(at(last, -v, -last.hz), at(last, v, -last.hz), at(q, w, q.hz), at(q, -w, q.hz)); }
    box(q, -w, w, -q.hz - 1, q.hz + 1); // a little longer: at a bend the piece in between has no room of its own
    last = q;
  }
  for (const {track, rear, last: end} of b.trains || []) for (let s = rear - 4; s < end + 6; s += 4) box({...track.place(s)}, -5, 5, -2.6, 2.6);
  return pieces;
}

// how far the point is outside the course, and which way is out; null when it is inside
export function outside(pieces, x, z) {
  let best = null, d = 1e9;
  for (const {p, x: cx, z: cz, r} of pieces) {
    if (hypot(x - cx, z - cz) - r > min(d, 30)) continue;
    let sign = 0, within = true;
    for (let i = 0; i < 4; i++) {
      const [ax, az] = p[i], [bx, bz] = p[(i + 1) % 4], ux = bx - ax, uz = bz - az, l = ux * ux + uz * uz;
      if (l < 1e-6) continue;
      const side = ux * (z - az) - uz * (x - ax);
      if (side * sign < 0) within = false;
      sign = sign || side;
      const t = max(0, min(1, ((x - ax) * ux + (z - az) * uz) / l)), ox = x - ax - ux * t, oz = z - az - uz * t, e = hypot(ox, oz);
      if (e < d) { d = e; best = {d: e, x: ox / (e || 1), z: oz / (e || 1)}; }
    }
    if (within) return null;
  }
  return best;
}
