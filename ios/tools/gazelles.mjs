// gazelles.mjs : the mountain gazelle of the web game (a/gazelles.txt, made in Blender) -> Data/Places/gazelles.things
//   node ios/tools/gazelles.mjs
// Three animals: male, female and young. Both sexes have horns: a male's are long, thick and ringed, a female's short, thin and smooth.
// The coat is painted dot by dot (gazelleSurface), so each point carries where it is on the resting body: uv0 is z and height, uv1 the distance from the middle and limb * 8 + paint.
import fs from 'node:fs';
import {write} from './things.mjs';
const file = Buffer.from(fs.readFileSync(new URL('../../a/gazelles.txt', import.meta.url), 'utf8'), 'base64');
const head = file.readUInt32BE(0), list = JSON.parse(file.subarray(4, 4 + head).toString());
const PAINT = ['coat', 'face', 'ear', 'leg', 'dark', 'horn'], SMOOTH_HORN = 6;
const triples = ([from, n], size, read) => Array.from({length: n / 3}, (_, i) => [0, 1, 2].map((k) => read(4 + head + from + (i * 3 + k) * size)));

const HORN = {y: .985, z: -.45}; // where they leave the skull
const female = ([x, y, z]) => { const side = Math.sign(x), t = y - HORN.y, root = .026; return [side * (root + (Math.abs(x) - root) * .5), HORN.y + t * .43, HORN.z + (z - HORN.z) * .5 - t * .12]; };

function animal(name, horns) {
  const o = {name: 'gazelle.' + name, p: [], n: [], uv: [], c: [], e: [], ix: []};
  for (const [part, q] of [...Object.entries(list.gazelle), ...horns ? Object.entries(list.horns) : []]) {
    const [limb, paint] = part.split('_'), first = o.p.length, tag = limb * 8 + (paint === 'horn' && horns === female ? SMOOTH_HORN : PAINT.indexOf(paint));
    const P = triples(q.p, 2, (at) => file.readInt16LE(at) / 8000).map((p) => paint === 'horn' ? horns(p) : p), N = triples(q.n, 1, (at) => file.readInt8(at) / 127), C = triples(q.c, 1, (at) => (file[at] / 255) ** 2);
    o.p.push(...P); o.n.push(...N.map((n) => { const l = Math.hypot(...n) || 1; return n.map((v) => v / l); })); o.c.push(...C);
    o.uv.push(...P.map((p) => [p[2], p[1]])); o.e.push(...P.map((p) => [Math.abs(p[0]), tag]));
    for (let i = 0; i < q.i[1]; i++) o.ix.push(first + file.readUInt16LE(4 + head + q.i[0] + i * 2));
  }
  return o;
}
const all = [animal('male', (p) => p), animal('female', female), animal('young', null)], {packed} = write(all, 'gazelles');
console.log(all.map((q) => `${q.name} ${q.p.length} points ${q.ix.length / 3} faces`).join(', '), (packed.length / 1e3).toFixed(0), 'KB packed');
