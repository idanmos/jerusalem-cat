// The large playground of Sacher Park, opened in 2021, and the Japanese peace bell. Their places are those of the map. From
// written sources: a tower of 16 metres with three slides, a rope bridge at nine metres to a second tower, a lion of robinia
// planks 5.4 metres high, a net of green rope, a yellow ball of two metres, a seat hung from a ten-metre track, triangles of
// cloth on grey poles, and a soft floor in blue, green and orange. How they are set out and how they look is an estimate.
import * as T from './three.js';
import {kit, SLATE, DARK} from './landmark.js';

const {PI, sin, cos, atan2, hypot} = Math;
const WOOD = 0xb88a58, PALEWOOD = 0xcaa06c, STEEL = 0xc9d0d3, POLE = 0x8b9296, ROPE = 0x3f8f55, YELLOW = 0xf0c02e, ORANGE = 0xe07b34, BLUE = 0x3b7fb8, GREEN = 0x6fa64b, CLOTH = 0xe9e2cf;

export function sacher(B, ground, {tower, second, lion, net, ball, omega, bell, pads, sails}) {
  const {site} = kit(B, ground), V = (x, y, z) => new T.Vector3(x, y, z), at = ([x, z], up = 0) => V(x, ground(x, z) + up, z);
  const rod = (a, b, r, color, kind = 'paint') => { // a pole or a rope from one point to another
    const d = b.clone().sub(a);
    B.geo(new T.CylinderGeometry(r, r, d.length(), r > .08 ? 10 : 5), new T.Matrix4().compose(a.clone().add(b).multiplyScalar(.5), new T.Quaternion().setFromUnitVectors(V(0, 1, 0), d.normalize()), V(1, 1, 1)), color, kind);
  };

  // the soft floor follows the slope
  const COLORS = [BLUE, GREEN, ORANGE];
  pads.forEach(([x, z, r], i) => {
    const g = new T.RingGeometry(.01, r, 32, Math.ceil(r / 1.5)).rotateX(-PI / 2), p = g.attributes.position;
    for (let k = 0; k < p.count; k++) p.setY(k, ground(x + p.getX(k), z + p.getZ(k)) + .24 + i * .012);
    B.geo(g, new T.Matrix4().makeTranslation(x, 0, z), COLORS[i % 3], 'plaster');
  });

  // a tower of posts and cabins, `decks` metres above the ground, with a pointed roof
  const cabins = ([x, z], high, decks, r) => {
    const {box, drum} = site(x, z, .4);
    for (let i = 0; i < 6; i++) { const a = i * PI / 3, px = cos(a) * r, pz = sin(a) * r; drum(px, -1, pz, .16, .13, high - 1.2, WOOD, 'wood', 8); }
    decks.forEach((up, k) => {
      drum(0, up - .2, 0, r + .25, r + .25, .2, PALEWOOD, 'wood', 6);
      for (let i = 0; i < 6; i++) for (let j = 0; j < 5; j++) { // walls of planks with gaps between them
        const a = i * PI / 3, b = a + PI / 3, t = (j + .5) / 5, px = (cos(a) * (1 - t) + cos(b) * t) * r, pz = (sin(a) * (1 - t) + sin(b) * t) * r;
        if ((i + k) % 3) box(px, up, pz, .2, j % 2 ? 1.5 : 1.75, .2, j % 2 ? WOOD : PALEWOOD, 'wood');
      }
    });
    drum(0, high - 2.4, 0, r + .7, .05, 2.4, [ORANGE, BLUE][decks.length % 2], 'paint', 6);
  };
  cabins(tower, 16, [2.8, 5.6, 8.4, 11], 2.1);
  cabins(second, 11.6, [3, 6, 9], 1.6);
  // three slides, by the height where they begin and the length of the way down
  for (const [turn, high, far, bend] of [[-.55, 11, 17, 5], [.5, 5.6, 15, -4], [1.7, 2.8, 6, 1.5]]) {
    const [x, z] = tower, dx = cos(turn), dz = sin(turn), base = ground(x, z), points = [];
    for (let i = 0; i <= 8; i++) { const t = i / 8, d = 2 + far * t, side = sin(t * PI * 1.5) * bend, px = x + dx * d - dz * side, pz = z + dz * d + dx * side, low = ground(px, pz) + .45; points.push(V(px, low + (base + high + .7 - low) * (1 - t) ** 1.35, pz)); }
    B.geo(new T.TubeGeometry(new T.CatmullRomCurve3(points), 40, .52, 10), new T.Matrix4(), STEEL, 'bronze');
    for (const i of [3, 5]) rod(points[i].clone().setY(ground(points[i].x, points[i].z) - .5), points[i], .09, POLE);
  }
  { // the rope bridge
    const a = at(tower, 9), b = at(second, 9), n = 26, side = V(-(b.z - a.z), 0, b.x - a.x).normalize().multiplyScalar(.5), point = (t) => a.clone().lerp(b, t).add(V(0, -1.1 * sin(t * PI), 0));
    for (let i = 0; i < n; i++) {
      const p = point((i + .5) / n), q = point((i + 1.5) / n);
      B.geo(new T.BoxGeometry(1, .07, .34), new T.Matrix4().makeRotationY(atan2(b.x - a.x, b.z - a.z)).setPosition(p.x, p.y, p.z), i % 2 ? WOOD : PALEWOOD, 'wood');
      for (const s of [-1, 1]) { const o = side.clone().multiplyScalar(s), up = V(0, 1.1, 0); rod(p.clone().add(o).add(up), q.clone().add(o).add(up), .035, ROPE); rod(p.clone().add(o), q.clone().add(o).add(up), .02, ROPE); }
    }
  }
  { // the lion of the city, sitting, out of planks
    const {box, drum} = site(...lion), put = (geo, x, y, z, color, kind = 'wood', rx = 0, ry = 0, rz = 0) => { const [lx, lz, turn] = lion; B.geo(geo, new T.Matrix4().makeRotationFromEuler(new T.Euler(rx, ry, rz)).setPosition(x, y, z).premultiply(new T.Matrix4().makeRotationY(turn).setPosition(lx, ground(lx, lz), lz)), color, kind); };
    for (let i = 0; i < 16; i++) { const a = i / 16 * 2 * PI; put(new T.BoxGeometry(.5, 3.1, .16), cos(a) * 1.15, 1.7, -.7 + sin(a) * 1.35, i % 2 ? WOOD : PALEWOOD, 'wood', -.16, PI / 2 - a, 0); }
    put(new T.SphereGeometry(1, 16, 10).scale(1.12, .75, 1.35), 0, 3.05, -.45, WOOD); // the back
    for (const s of [-1, 1]) {
      drum(s * .75, -.3, .95, .34, .3, 2.9, PALEWOOD, 'wood', 8); box(s * .75, 0, 1.3, .8, .42, 1.1, WOOD, 'wood');
      put(new T.CylinderGeometry(1, 1, .5, 12), s * 1.25, .95, -.7, WOOD, 'wood', 0, 0, PI / 2); box(s * 1.4, 0, .3, .65, .4, 1.3, PALEWOOD, 'wood');
    }
    for (const [n, long, z, color] of [[22, 1.75, .5, 0x8a5a32], [18, 1.45, .72, 0xa9713d]]) for (let i = 0; i < n; i++) { const a = i / n * 2 * PI; put(new T.BoxGeometry(.3, long, .14).translate(0, long / 2, 0), 0, 3.75, z, i % 3 ? color : WOOD, 'wood', 0, 0, a); }
    for (let i = 0; i < 6; i++) box(0, 2.85 + i * .3, .95, 1.5 - Math.abs(i - 2.6) * .22, .27, .4, i % 2 ? PALEWOOD : 0xd9b47e, 'wood');
    box(0, 3.05, 1.3, .85, .62, .5, 0xd9b47e, 'wood'); box(0, 3.55, 1.5, .36, .2, .3, DARK, 'plain');
    for (const s of [-1, 1]) { put(new T.SphereGeometry(.13, 12, 8), s * .38, 3.98, 1.17, DARK, 'paint'); box(s * .62, 4.55, .8, .42, .42, .2, WOOD, 'wood'); }
    put(new T.CylinderGeometry(.1, .1, 2.6, 8), 1, 1.6, -2.4, WOOD, 'wood', -.7, 0, -.3); put(new T.SphereGeometry(.34, 10, 8), 1.4, 2.75, -3.2, 0x8a5a32, 'wood');
  }
  { // the net of green rope around a mast
    const top = at(net, 6), feet = [0, 1, 2, 3, 4, 5, 6, 7].map((i) => at([net[0] + cos(i * PI / 4) * 3.6, net[1] + sin(i * PI / 4) * 3.6], .1));
    rod(at(net, -.5), top, .14, POLE);
    feet.forEach((f, i) => { rod(f, top, .035, ROPE); for (let k = 1; k < 7; k++) rod(f.clone().lerp(top, k / 7), feet[(i + 1) % 8].clone().lerp(top, k / 7), .025, ROPE); });
  }
  B.geo(new T.SphereGeometry(1, 24, 16), new T.Matrix4().setPosition(at(ball, .85)), YELLOW, 'paint');
  { // the seat that swings along a track
    const [[x0, z0], [x1, z1]] = omega, base = Math.max(ground(x0, z0), ground(x1, z1)), n = 14, point = (t) => V(x0 + (x1 - x0) * t, base + 3.4 - 1.1 * sin(t * PI), z0 + (z1 - z0) * t);
    for (let i = 0; i < n; i++) rod(point(i / n), point((i + 1) / n), .1, ORANGE);
    for (const t of [0, 1]) for (const s of [-1, 1]) { const p = point(t); rod(V(p.x + s * .2, ground(p.x, p.z) - .4, p.z + s * 1.3), p, .09, POLE); }
    const p = point(.32); rod(p.clone().add(V(0, -1.5, 0)), p, .03, DARK); B.geo(new T.CylinderGeometry(.3, .3, .12, 14), new T.Matrix4().setPosition(p.x, p.y - 1.55, p.z), BLUE, 'paint');
  }
  for (const corners of sails) { // three-cornered shades, each corner on its own pole
    const [a, b, c] = corners.map(([x, z, up]) => { const p = at([x, z], up); rod(at([x, z], -.5), p, .09, POLE); return p; }), g = new T.BufferGeometry(), P = [], I = [], N = 6, middle = a.clone().add(b).add(c).divideScalar(3), index = (i, j) => i * (i + 1) / 2 + j;
    for (let i = 0; i <= N; i++) for (let j = 0; j <= i; j++) { // the edges are drawn in, the middle hangs a little
      const u = 1 - i / N, w = j / N, v = 1 - u - w, edge = 4 * Math.max(u * v * (1 - w), v * w * (1 - u), w * u * (1 - v)), p = a.clone().multiplyScalar(u).addScaledVector(b, v).addScaledVector(c, w).lerp(middle, .2 * edge);
      P.push(p.x, p.y - .25 * edge, p.z);
      if (i < N) { I.push(index(i, j), index(i + 1, j), index(i + 1, j + 1)); if (j < i) I.push(index(i, j), index(i + 1, j + 1), index(i, j + 1)); }
    }
    g.setAttribute('position', new T.Float32BufferAttribute(P, 3)); g.setIndex(I); g.computeVertexNormals();
    if (g.attributes.normal.getY(0) < 0) { g.setIndex(I.reverse()); g.computeVertexNormals(); }
    B.geo(g, new T.Matrix4(), CLOTH, 'linen');
    const under = g.clone(); under.setIndex([...g.index.array].reverse()); under.computeVertexNormals(); under.translate(0, -.02, 0); B.geo(under, new T.Matrix4(), CLOTH, 'linen');
  }
  { // the peace bell under its roof
    const {box, drum, lathe} = site(...bell);
    box(0, -.6, 0, 4.4, .9, 4.4, 0xd9ccb0);
    for (const px of [-1.5, 1.5]) for (const pz of [-1.5, 1.5]) box(px, .3, pz, .28, 3, .28, 0x8e3b2c, 'wood');
    box(0, 3.2, 0, 3.6, .25, 3.6, 0x8e3b2c, 'wood');
    drum(0, 3.4, 0, 3.4, .3, 1.5, SLATE, 'bronze', 4);
    lathe(0, 1.2, 0, [[.62, 0], [.6, .3], [.55, 1.1], [.42, 1.5], [.08, 1.65], [.05, 2]], 0x5b6a58, 'bronze');
  }
}
