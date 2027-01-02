// cat.mjs : the cat of the web game (a/cat, cat2, scarf) -> Data/cat.body. The skin is the fine model, the scarf and the whiskers; the fur grows from the light one.
//   node ios/tools/cat.mjs
// cat.body: "BODY", number of parts, for each part the number of points and of indices; then the points (32 bytes, see Fur.metal) and the indices of each
import fs from 'node:fs';
const root = new URL('../../', import.meta.url), HEAD = 4;
const read = (n) => {
  const b = Buffer.from(fs.readFileSync(new URL(`a/${n}.txt`, root), 'latin1'), 'base64'), h = b.readUInt32LE(0), m = JSON.parse(b.subarray(4, 4 + h)), o = 4 + h;
  const at = (k, C) => m[k] && new C(b.buffer.slice(b.byteOffset + o + m[k][0], b.byteOffset + o + m[k][0] + m[k][1] * C.BYTES_PER_ELEMENT));
  return {place: at('position', Int16Array), normal: at('normal', Int8Array), comb: at('comb', Int8Array), fur: at('fur', Uint8Array), bones: at('skinIndex', Uint8Array), weights: at('skinWeight', Uint8Array), coats: [0, 1, 2, 3, 4].map((i) => at('color' + i, Uint8Array)), index: at('index', Uint16Array)};
};
const mesh = () => ({points: [], index: []});
const add = (to, g, color, coat = 0) => {
  const first = to.points.length;
  for (let i = 0; i < g.place.length / 3; i++) {
    const p = Buffer.alloc(32), k = i * 3, q = i * 4;
    for (let j = 0; j < 3; j++) { p.writeInt16LE(g.place[k + j], j * 2); p.writeInt8(g.normal[k + j], 8 + j); p.writeInt8(g.comb ? g.comb[k + j] : 0, 12 + j); p[16 + j] = color ? color[j] : g.coats[coat][k + j]; }
    p[19] = g.fur ? g.fur[i] : 0;
    for (let j = 0; j < 4; j++) { p[20 + j] = g.bones[q + j]; p[24 + j] = g.weights[q + j]; }
    to.points.push(p);
  }
  for (const i of g.index) to.index.push(first + i);
};
const skin = mesh(), fur = mesh(), light = read('cat2'), others = [1, 2, 3, 4].map((coat) => { const m = mesh(); add(m, light, null, coat); return m; }), eyes = [0, 1, 2, 3, 4].map(mesh);
add(skin, read('cat'));
// Narrow the scarf along the neck axis without stretching its circumference.
// Leave the kerchief point on its own bone so it can fold under the cape.
const scarf = read('scarf');
for (let i = 0; i < scarf.place.length; i += 3) {
    const x = scarf.place[i] / 6000, y = scarf.place[i + 1] / 6000, z = scarf.place[i + 2] / 6000;
    const band = Math.min(1, Math.max(0, (-z - .96) / .27));
    const seam = (y - 2.45) * .54 - (z + 1.43) * .84;
    const offset = band * (.031 + .035 * Math.sin(6 * x + 1.1) - .32 * seam);
    scarf.place[i] = Math.round(6000 * x * (1 - .058 * band));
    scarf.place[i + 1] = Math.round(6000 * (y + offset * .54));
    scarf.place[i + 2] = Math.round(6000 * (z - offset * .84));
}
const collar = skin.points.length;
add(skin, scarf, [173, 41, 28]);
for (const point of skin.points.slice(collar)) point.writeUInt32LE(2, 28);
add(fur, light);
// Rounded nasal leather anchored to the head. The final word tags this patch in Fur.metal.
// Rings taper towards the philtrum. The back sits inside both sides of the muzzle.
{
    const nose = {place: [], normal: [], bones: [], weights: [], index: []};
    const around = 32, rows = 12;
    for (let j = 0; j <= rows; ++j) {
        const theta = (j + .02) / rows * Math.PI * .59;
        for (let i = 0; i < around; ++i) {
            const a = 2 * Math.PI * i / around;
            const x = Math.cos(a) * Math.sin(theta), y = Math.sin(a) * Math.sin(theta);
            const z = Math.cos(theta);
            const point = [.084 * x * (1 + .43 * y), 2.862 + .056 * y - .009 * Math.cos(3 * a) ** 2 * Math.max(0, y), -2.556 - .069 * z + .013 * y];
            const norm = [x, 1.33 * y - .35 * x * x + .19 * z, -z];
            nose.place.push(...point.map(v => Math.round(6000 * v)));
            nose.normal.push(...norm.map(v => Math.round(127 * v / Math.hypot(...norm))));
            nose.bones.push(HEAD, 0, 0, 0);
            nose.weights.push(255, 0, 0, 0);
            const k = j * around + i, next = j * around + (i + 1) % around;
            if (j < rows) nose.index.push(k, next, k + around, next, next + around, k + around);
            if (j === 0 && i > 0 && i < around - 1) nose.index.push(0, next, k);
        }
    }
    const start = skin.points.length;
    add(skin, nose, [204, 117, 108]);
    for (const point of skin.points.slice(start)) point.writeUInt32LE(1, 28);
}
// whiskers and brows, thin bent blades on the head
const P = [];
const hair = (a, b, c, w) => { let last; for (let i = 0; i <= 7; i++) { const t = i / 7, q = [0, 1, 2].map((k) => a[k] * (1 - t) ** 2 + 2 * b[k] * t * (1 - t) + c[k] * t * t), r = w * (1 - t * .92); if (last) for (const ax of [1, 2]) { const o = (p, s, v) => p.map((x, k) => k === ax ? x + s * v : x), [A, B, C, D] = [o(last[0], -1, last[1]), o(last[0], 1, last[1]), o(q, -1, r), o(q, 1, r)]; P.push(A, B, C, C, B, D, C, B, A, D, B, C); } last = [q, r]; } };
for (const s of [-1, 1]) {
  for (let i = 0; i < 9; i++) { const y = 2.755 + (i % 3) * .032, z = -2.56 + Math.floor(i / 3) * .045, l = .46 + .24 * ((i * 7) % 5) / 5, u = (i % 3 - 1) * .24; hair([s * .13, y, z + .05], [s * (.12 + l * .55), y + .05 + u * .4, z - .09], [s * (.12 + l), y - .12 + u, z + .16 + .1 * (i % 2)], .0028); }
  for (let i = 0; i < 3; i++) hair([s * (.14 + i * .03), 3.14, -2.26], [s * (.17 + i * .06), 3.3, -2.33], [s * (.24 + i * .08), 3.42 - .03 * i, -2.24], .003);
}
add(skin, {place: P.flat().map((v) => Math.round(v * 6000)), normal: P.flatMap(() => [0, 127, 0]), bones: P.flatMap(() => [HEAD, 0, 0, 0]), weights: P.flatMap(() => [255, 0, 0, 0]), index: P.map((_, i) => i)}, [255, 250, 240]);
// eyes: balls on the head, marked by a 1 in the spare place. Their colour is worked out in the shader
for (const side of [-1, 1]) {
  const g = {place: [], normal: [], bones: [], weights: [], index: []}, W = 24, H = 16, IRIS = [[185, 143, 52], [134, 165, 88], [196, 138, 48], [111, 163, 184], [134, 165, 88]];
  for (let j = 0; j <= H; j++) for (let i = 0; i <= W; i++) { const a = i / W * 2 * Math.PI, b = j / H * Math.PI, n = [Math.sin(b) * Math.cos(a), Math.cos(b), Math.sin(b) * Math.sin(a)]; g.place.push(...[side * .18, 2.965, -2.33].map((v, k) => Math.round((v + n[k] * .1365) * 6000))); g.normal.push(...n.map((v) => Math.round(v * 127))); g.bones.push(HEAD, 0, 0, 0); g.weights.push(255, 0, 0, 0); }
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) { const q = j * (W + 1) + i; g.index.push(q, q + 1, q + W + 1, q + 1, q + W + 2, q + W + 1); }
  [skin, ...eyes.slice(1)].forEach((to, coat) => { const from = to.points.length; add(to, g, IRIS[coat]); for (const q of to.points.slice(from)) q.writeInt16LE(1, 6); });
}
// the parts, in this order: skin of the hero, its fur; then for each street cat and kitten (coats 1 to 4) the light body, and its eyes
const all = [skin, fur, ...others.flatMap((m, i) => [m, eyes[i + 1]])];
const head = Buffer.alloc(8 + all.length * 8); head.write('BODY'); head.writeUInt32LE(all.length, 4);
all.forEach((m, i) => { head.writeUInt32LE(m.points.length, 8 + i * 8); head.writeUInt32LE(m.index.length, 12 + i * 8); });
fs.writeFileSync(new URL('ios/Data/cat.body', root), Buffer.concat([head, ...all.flatMap((m) => [...m.points, Buffer.from(new Uint32Array(m.index).buffer)])]));
console.log(all.map((m) => `${m.points.length} ${m.index.length / 3}`).join(' | '));
