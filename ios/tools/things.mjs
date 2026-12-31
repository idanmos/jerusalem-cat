// things.mjs : shapes -> Data/Places/<name>.things, in the format of tools/bake.cpp (44 bytes a point), packed like the shapes of a course
import fs from 'node:fs';
import zlib from 'node:zlib';
const {max, min, hypot, round, sqrt} = Math;

/// pieces: {name: <material>.<what>, p, n, uv, c: a list for each point, ix: faces}, and e, two more numbers for each point, if it has them
export function write(pieces, name) {
  const heads = [], points = [], index = []; let v0 = 0, i0 = 0;
  for (const q of pieces) {
    const n = q.p.length, b = Buffer.alloc(n * 44), h = Buffer.alloc(64), low = [1e9, 1e9, 1e9], high = [-1e9, -1e9, -1e9];
    q.p.forEach((p, i) => {
      const N = q.n[i], o = i * 44, a = Math.abs(N[1]) > .9 ? [1, 0, 0] : [0, 1, 0], x = [a[1] * N[2] - a[2] * N[1], a[2] * N[0] - a[0] * N[2], a[0] * N[1] - a[1] * N[0]], l = hypot(...x) || 1, t = x.map((v) => v / l), u = [N[1] * t[2] - N[2] * t[1], N[2] * t[0] - N[0] * t[2], N[0] * t[1] - N[1] * t[0]];
      for (let k = 0; k < 3; k++) { b.writeFloatLE(p[k], o + k * 4); low[k] = min(low[k], p[k]); high[k] = max(high[k], p[k]); [N, t, u].forEach((d, j) => b.writeInt8(max(-127, min(127, round(d[k] * 127))), o + 12 + j * 4 + k)); b[o + 32 + k] = round(sqrt(max(0, min(1, q.c[i][k]))) * 255); }
      b.writeInt8(127, o + 15); b.writeFloatLE(q.uv[i][0], o + 24); b.writeFloatLE(q.uv[i][1], o + 28); b[o + 35] = 255; if (q.e) { b.writeFloatLE(q.e[i][0], o + 36); b.writeFloatLE(q.e[i][1], o + 40); }
    });
    h.write(q.name); [v0, n, i0, q.ix.length].forEach((v, k) => h.writeUInt32LE(v, 24 + k * 4)); [...low, ...high].forEach((v, k) => h.writeFloatLE(v, 40 + k * 4));
    heads.push(h); points.push(b); index.push(Buffer.from(new Uint32Array(q.ix).buffer)); v0 += n; i0 += q.ix.length;
  }
  const count = Buffer.alloc(8); count.write('CAT1'); count.writeUInt32LE(pieces.length, 4);
  const whole = Buffer.concat([count, ...heads, ...points, ...index]), packed = zlib.deflateRawSync(whole, {level: 9});
  fs.writeFileSync(new URL(`../Data/Places/${name}.things`, import.meta.url), packed);
  return {whole, packed};
}
