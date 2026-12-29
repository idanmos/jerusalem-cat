// The neighbourhood to roam in: its streets from the map, and what stands along their walls: crates, plants, fruit, things for a cat
// to play with, three kittens, and pomegranates in the alleys and up on the roofs. Built around the real houses, never through them.
import {inside, polyIn} from './city.js';
import {lerp, rng} from './world.js';

const {sin, cos, abs, hypot, min, max, atan2, floor, PI} = Math;
const FRUIT = .34; // how high it hangs, for a cat as large as life
const TALL = 13; // the highest house whose roof gets fruit

// the height of a house, as buildCity gives it
export function topOf(e, ground) {
  let lo = 1e9, mid = 0;
  for (const q of e.p) { const h = ground.at(q[0], q[1]); lo = min(lo, h); mid += h / e.p.length; }
  return max(mid, lo + .5) + e.h;
}
const middle = (p) => [0, 1].map((k) => p.reduce((s, q) => s + q[k], 0) / p.length);

// fills the neighbourhood. `b` is the Builder of the place
export function wander(b, {at: [cx, cz], far, start}) {
  const {D, ground} = b, r = rng(4242), G = (x, z) => ground.at(x, z);
  b.bound = {x: cx, z: cz, r: far};
  const houses = D.b.filter((e) => hypot(e.p[0][0] - cx, e.p[0][1] - cz) < far + 40);
  const indoors = (x, z, grow = 0) => houses.some((e) => hypot(e.p[0][0] - x, e.p[0][1] - z) < 60 && (inside(e.p, x, z) || grow && polyIn(e.p, x, z) < grow));
  // the streets, as the city knows them by name
  b.paths = []; b.streets = [];
  for (const [, a] of D.names) {
    let line = [];
    const end = () => { if (line.length > 2) b.paths.push(line); line = []; };
    for (let i = 0; i < a.length - 2; i += 2) {
      const [x0, z0, x1, z1] = a.slice(i, i + 4).map((v) => v / 10), n = max(1, Math.round(hypot(x1 - x0, z1 - z0) / 3));
      for (let k = 0; k < n; k++) {
        const x = lerp(x0, x1, k / n), z = lerp(z0, z1, k / n);
        if (hypot(x - cx, z - cz) > far - 3 || indoors(x, z, .8)) { end(); continue; }
        line.push([x, z]); b.streets.push([x, z, G(x, z)]);
      }
    }
    end();
  }
  const near = (x, z) => b.streets.reduce((o, q) => { const d = hypot(q[0] - x, q[1] - z); return d < o[1] ? [q, d] : o; }, [null, 1e9])[0];
  const first = near(...start), ahead = b.streets.filter((q) => { const d = hypot(q[0] - first[0], q[1] - first[1]); return d > 7 && d < 13; })[0], yaw = atan2(first[0] - ahead[0], first[1] - ahead[1]);
  b.plat({kind: 'earth', x: first[0], y: first[2], z: first[1], hx: 1e3, hz: 1e3, yaw, c: cos(yaw), s: sin(yaw)});
  b.route = b.streets.filter((_, i) => i % 4 === 0).map(([x, z, y]) => [x, y, z]);

  // what stands by the walls: from a point of a street to the side, until a house is met
  b.boxes = []; b.spots = [];
  const wall = (q, a) => { for (let d = 1; d < 5.5; d += .1) { const x = q[0] + sin(a) * d, z = q[1] + cos(a) * d; if (indoors(x, z)) return {x: q[0] + sin(a) * (d - .1), z: q[1] + cos(a) * (d - .1), d}; } return null; };
  const taken = [], free = (x, z, more) => taken.every(([a, c, d]) => hypot(a - x, c - z) > d + more), kinds = ['rug', 'pot', 'nap'];
  const box = (x, z, a, w, d, h) => { const c = cos(a), s = sin(a), y = G(x, z); b.boxes.push({p: [[-w, -d], [w, -d], [w, d], [-w, d]].map(([u, v]) => [x + u * c + v * s, z - u * s + v * c]), y: y + h, cx: x, cz: z, r: hypot(w, d)}); };
  b.streets.forEach((q, i) => {
    const next = b.streets[i + 1];
    if (!next || i % 2 || hypot(next[0] - q[0], next[1] - q[1]) > 4) return;
    const along = atan2(next[0] - q[0], next[1] - q[1]), s = r() < .5 ? 1 : -1, w = wall(q, along + s * PI / 2);
    if (!w || w.d < 1.5) return;
    const face = along - s * PI / 2, put = (d) => [w.x + sin(face) * d, w.z + cos(face) * d]; // from the wall into the street
    if (b.spots.length < 14 && i % 10 === 0) { const kind = kinds[b.spots.length % 3], [x, z] = put(kind === 'nap' ? .4 : .14); if (free(x, z, 3)) { b.spots.push({kind, x, z, y: G(x, z), yaw: face, size: b.L.small}); taken.push([x, z, 1.4]); return; } }
    const [x, z] = put(.42), y = G(x, z), k = r();
    if (!free(x, z, 1.1)) return;
    taken.push([x, z, 1]);
    const B = b.bin();
    if (k < .34) { // crates, one on the other: the first step to a roof
      const n = 1 + floor(r() * 3);
      for (let j = 0; j < n; j++) B.model('crate', x + (r() - .5) * .1, y + j * .36, z + (r() - .5) * .1, face + (r() - .5) * .3, 1.1);
      box(x, z, face, .36, .26, n * .36);
    } else if (k < .62) b.planter(x, z, y, .7);
    else if (k < .74) b.basket(x, z, y, r() * 6, .55);
    else if (k < .88) { B.model('chair', x, y, z, face + PI + (r() - .5) * .5, 1); }
    b.n++;
  });

  // pomegranates along the alleys and on the roofs that can be reached, three kittens to find, and one golden one up high
  for (let i = 5; i < b.streets.length; i += 7) { const [x, z, y] = b.streets[i]; if (free(x, z, .4)) for (let k = 0; k < 3; k++) if (b.streets[i + k]) b.pom(b.streets[i + k][0], b.streets[i + k][2] + FRUIT, b.streets[i + k][1]); }
  const flat = houses.filter((e) => e.k !== 1 && e.k !== 2 && hypot(...middle(e.p).map((v, k) => v - [cx, cz][k])) < far - 10).map((e) => { const [x, z] = middle(e.p); return {e, x, z, y: topOf(e, ground)}; }).filter((q) => inside(q.e.p, q.x, q.z) && polyIn(q.e.p, q.x, q.z) > 1.6);
  const order = flat.sort((p, q) => p.e.h - q.e.h);
  order.forEach((q, i) => { if (i % 2 === 0) for (let k = 0; k < 4; k++) b.pom(q.x + cos(k * PI / 2) * 1.1, q.y + FRUIT, q.z + sin(k * PI / 2) * 1.1); });
  const apart = [];
  for (const q of [...order.filter((q) => q.e.h < 9)].sort(() => r() - .5)) if (apart.length < 2 && apart.every((o) => hypot(o.x - q.x, o.z - q.z) > 45)) apart.push(q);
  const corner = [...b.streets].sort((p, q) => hypot(q[0] - first[0], q[1] - first[1]) - hypot(p[0] - first[0], p[1] - first[1])).find(([x, z]) => free(x, z, .8));
  for (const [x, y, z] of [...apart.map((q) => [q.x, q.y, q.z]), [corner[0], corner[2], corner[1]]]) b.items.push({t: 'kit', x, y, z, r: 1, yaw: r() * 6});
  const high = order.filter((q) => q.e.h < TALL).at(-1);
  if (high) b.items.push({t: 'secret', x: high.x, y: high.y + .5, z: high.z, r: .9});
}
