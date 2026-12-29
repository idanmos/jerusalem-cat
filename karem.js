// Ein Karem: the bell tower of St John in the middle of the village, Mary's Spring with its small minaret, the Church of
// the Visitation, and the golden domes of the Russian cathedral above them all. Places and outlines are those of the map;
// heights and details are estimates.
import * as T from './three.js';
import {kit, STONE, PALE, WHITE, DARK, SLATE, TILE, GOLD} from './landmark.js';

const {PI, sin, cos} = Math;

// `outline` holds the true outlines of the three old buildings
export function karem(B, ground, outline) {
  const {site, mass, windows, each} = kit(B, ground);
  fields(B, ground, outline);

  { // St John: a tall square tower with bands of stone, open arches for the bells and a dark, bulging spire
    const {box, lathe, arch, cross, drum} = site(-4707, 1868, -.35), W = 6.4;
    box(0, -2, 0, W, 29, W, STONE);
    for (const up of [9.5, 17.5, 26.6]) box(0, up, 0, W + .7, .5, W + .7, PALE);
    each((a) => { arch(0, 19.4, 0, a, W / 2 + .04, 1.9, 4); arch(0, 12, 0, a, W / 2 + .04, .9, 1.9); });
    each((a) => { const s = W / 2 - .3; drum(cos(a + PI / 4) * s * 1.414, 27.1, sin(a + PI / 4) * s * 1.414, .35, .05, 2, PALE, 'ashlar', 6); });
    drum(0, 27, 0, 2.7, 2.6, 2, STONE, 'ashlar', 8);
    lathe(0, 29, 0, [[3, 0], [3.1, .5], [2.9, 1.6], [2.1, 2.9], [1.2, 3.9], [.85, 5], [.6, 7.4], [.1, 10.4]], SLATE, 'bronze', 8);
    cross(0, 39.2, 0, 1.1, SLATE, 'bronze');
  }
  { // the church itself, and the dome over its middle
    const top = ground(-4683, 1877) + 9.5;
    mass(outline.john, top, STONE);
    windows(outline.john, top - 3.2, 1.1, 2.2, 6);
    const {drum, lathe, cross} = site(-4683, 1876, -.35, 9);
    drum(0, 0, 0, 4.6, 4.6, 2.6, PALE, 'ashlar', 8);
    lathe(0, 2.6, 0, [[4.8, 0], [4.5, 1.4], [3.4, 2.9], [1.8, 3.8], [.1, 4.2]], 0x8a9294, 'bronze');
    cross(0, 6.7, 0, .8, SLATE, 'bronze');
  }
  { // Mary's Spring: the arch in the wall where the water comes out, and the minaret of the small mosque above it
    const {box, drum, lathe, arch} = site(-4863, 2169, -.05), top = ground(-4863, 2169) + 4.4;
    mass(outline.spring, top, STONE);
    windows(outline.spring, top - 2, .8, 1.3, 5);
    box(8, -1, 7.4, 13, 5.4, 2.4, STONE);
    for (const px of [4.4, 11.4]) arch(px, 0, 7.4, 0, 1.24, 3, 1.5);
    arch(-6, 1, 5.6, 0, .3, 1.5, 2);
    box(-13, 0, -2, 3.4, 11.5, 3.4, STONE);
    box(-13, 11.4, -2, 4.2, .5, 4.2, PALE);
    drum(-13, 11.9, -2, 1.25, 1.15, 3, STONE, 'ashlar', 8);
    lathe(-13, 14.9, -2, [[1.5, 0], [1.4, .7], [.8, 1.5], [.1, 2.2]], PALE, 'plaster', 16);
  }
  { // the Visitation: a convent on a high terrace, the church with a tiled roof and a mosaic on its front, a slim bell tower
    const x = -5188, z = 2257, turn = -.58, top = ground(x, z) + 5;
    mass(outline.visit, top, STONE);
    windows(outline.visit, top - 2.6, 1, 1.7, 5.5);
    const {put, box, arch, cross, drum, lathe} = site(x, z, turn, 5), LONG = 25, WIDE = 13, HIGH = 9;
    box(0, 0, 0, WIDE, HIGH, LONG, PALE);
    for (const s of [-1, 1]) for (let i = -2; i <= 2; i++) arch(0, 3.6, i * 4.6, s * PI / 2, WIDE / 2 + .04, 1.2, 2.8);
    const roof = new T.CylinderGeometry(.01, WIDE / Math.SQRT2 + .5, 4, 4, 1).rotateY(PI / 4).scale(1, 1, (LONG + 1) / (WIDE + 1));
    B.geo(roof, new T.Matrix4().makeRotationY(turn).setPosition(x, top + HIGH + 2, z), TILE, 'plaster');
    const front = -LONG / 2; // the front looks north, to the stairs that come up from the spring
    box(0, 0, front - .3, WIDE + .4, HIGH + .6, .8, WHITE);
    box(0, 3.6, front - .75, 7.4, 4.6, .12, GOLD, 'plaster');
    box(0, 3.9, front - .82, 6.8, 4, .12, 0x74b4e0, 'plaster');
{ // the mosaic: Mary rides to Ein Karem on a donkey, with Nazareth behind her
      let n = 0;
      const flat = (geo, px, up, color, sx = 1, sy = 1) => put(geo.scale(sx, sy, 1), -px, up, front - .85 - .012 * ++n, color, 'plaster', PI);
      const disc = (px, up, rx, ry, color) => flat(new T.CircleGeometry(1, 20), px, up, color, rx, ry), slab = (px, up, w, h, color) => flat(new T.PlaneGeometry(w, h), px, up, color);
      slab(0, 4.35, 6.8, .9, 0x9a8f4e); disc(-1.6, 4.7, 1.7, .5, 0x86924c); disc(1.9, 4.7, 1.5, .4, 0x86924c);
      for (const [px, h] of [[-2.9, .9], [-2.45, 1.25], [-2, .8]]) slab(px, 4.95 + h / 2, .4, h, 0xf0e2bd);
      for (const px of [-.55, -.25, .75, 1.05]) slab(px, 4.35, .13, .8, 0x6d5138);
      disc(.25, 4.95, 1, .42, 0x8d6a45); disc(1.3, 5.45, .34, .22, 0x8d6a45); slab(1.05, 5.25, .28, .6, 0x8d6a45); slab(1.15, 5.8, .1, .35, 0x6d5138);
      disc(.1, 6.75, .42, .42, GOLD); disc(.1, 5.7, .42, .85, 0x24508c); disc(.1, 6.65, .27, .32, 0xf5f1e6); disc(.14, 6.62, .16, .2, 0xd9a67c);
      for (const [px, up] of [[2.5, 7.1], [-1.7, 7.2]]) { disc(px, up, .55, .2, 0xf5f1e6); disc(px + .4, up + .2, .17, .17, GOLD); }
    }
    for (const px of [-3.6, 0, 3.6]) arch(px, 0, front, PI, .74, 2, 1.9);
    // the courtyard: opposite the doors, a wall with the prayer of Mary on ceramic tablets, one for each language; the two women; the gate and its steep steps
    const wall = -23.6;
    box(3, 0, wall - .4, 17, 3.7, .7, STONE); box(3, 3.7, wall - .4, 17.5, .3, 1, PALE);
    for (let i = 0; i < 42; i++) { const px = -4.4 + (i % 14) * 1.14, up = .75 + Math.floor(i / 14) * .95; box(px, up, wall, .92, .82, .08, 0x2f6db0, 'paint'); box(px, up + .07, wall + .03, .78, .68, .07, 0xf6f3e8, 'paint'); for (const row of [.2, .33, .46, .59]) box(px, up + row, wall + .05, .6, .03, .06, 0x54647c, 'paint'); }
    for (const [px, s] of [[1.2, 1], [2.3, 1.04]]) { lathe(px, .5, -18, [[.42, 0], [.36, .5], [.27, 1], [.3, 1.32], [.13, 1.5]].map(([r, y]) => [r * s, y * s]), 0x6f5a3c, 'bronze'); put(new T.SphereGeometry(.17, 14, 10), px, .5 + 1.62 * s, -18, 0x6f5a3c, 'bronze'); }
    box(1.75, 0, -18, 2.4, .5, 1.5, PALE);
    for (const px of [-10.6, -6.6]) { box(px, 0, wall - .4, 1, 4.2, 1, STONE); drum(px, 4.2, wall - .4, .6, .05, .7, PALE, 'ashlar', 4); }
    for (let i = 0; i < 26; i++) box(-8.6, -.34 * (i + 1) - 6, wall - 2 - i * .46, 3.4, 6, .5, PALE);
    for (const px of [-10.5, -6.7]) for (let i = 0; i < 9; i++) box(px, -1.02 * (i + 1) - 5, wall - 2.4 - i * 1.38, .35, 6.2, 1.4, STONE);
    const [tx, tz, W] = [9.4, -7, 4.2];
    box(tx, -3, tz, W, 24, W, PALE);
    each((a) => arch(tx, 14.6, tz, a, W / 2 + .04, 1.6, 3.2));
    for (const up of [12.6, 20.8]) box(tx, up, tz, W + .6, .45, W + .6, STONE);
    drum(tx, 21.2, tz, 3.1, .05, 5, TILE, 'plaster', 4);
    cross(tx, 25.8, tz, .9, SLATE, 'bronze');
  }
  { // the Russian cathedral: pale walls with round gables, a large dome and four smaller ones, all gold
    const {box, drum, lathe, arch, cross} = site(-5202, 2398, 0, 2);
    const onion = (r) => [[.84, 0], [1.1, .32], [1.17, .68], [1.06, 1.08], [.72, 1.52], [.36, 1.9], [.13, 2.3], [.03, 2.7]].map(([a, b]) => [a * r, b * r]);
    box(3, -16, 0, 44, 16, 32, STONE); // the terrace it stands on
    box(0, -1, 0, 31, 14, 21, WHITE, 'plaster');
    box(0, 12.8, 0, 32, .7, 22, PALE);
    box(17, -1, 0, 5, 8, 10, WHITE, 'plaster'); // the way in, towards the village
    box(17, 7, 0, 5.6, .5, 10.6, PALE);
    arch(17, .4, 0, PI / 2, 2.54, 3, 3.4);
    for (const px of [-11, -5.5, 0, 5.5, 11]) for (const yaw of [0, PI]) { arch(px, 1.4, 0, yaw, 10.54, 1.5, 3.6); arch(px, 8, 0, yaw, 10.54, 1.2, 2); }
    for (const pz of [-7.4, 7.4]) for (const yaw of [PI / 2, -PI / 2]) { arch(0, 1.4, pz, yaw, 15.54, 1.5, 3.6); arch(0, 8, pz, yaw, 15.54, 1.2, 2); }
    const dome = (px, pz, r, tall) => {
      drum(px, 13.4, pz, r, r, tall, WHITE, 'plaster', 24);
      for (let i = 0; i < 8; i++) arch(px, 13.4 + tall * .28, pz, i * PI / 4, r + .03, r * .3, tall * .42);
      drum(px, 13.2 + tall, pz, r * 1.08, r * 1.08, .4, PALE, 'plaster', 24);
      lathe(px, 13.6 + tall, pz, onion(r), GOLD, 'gold', 32);
      cross(px, 13.5 + tall + r * 2.7, pz, r * .42);
    };
    dome(0, 0, 4.6, 7.4);
    for (const px of [-10, 10]) for (const pz of [-6.6, 6.6]) dome(px, pz, 2.3, 4.6);
  }
}

// the slopes around the village: old farming terraces held by walls of field stone, and rows of vines on some of them
function fields(B, ground, {walls = [], vines = []}) {
  walls.forEach((w, n) => {
    for (let i = 2; i < w.length; i += 2) {
      const [x0, z0, x1, z1] = [w[i - 2], w[i - 1], w[i], w[i + 1]].map((v) => v / 10), long = Math.hypot(x1 - x0, z1 - z0), parts = Math.max(1, Math.round(long / 5));
      for (let k = 0; k < parts; k++) {
        const at = (t) => { const x = x0 + (x1 - x0) * t, z = z0 + (z1 - z0) * t; return new T.Vector3(x, ground(x, z), z); }, a = at(k / parts), b = at((k + 1) / parts), mid = a.clone().add(b).multiplyScalar(.5);
        const m = new T.Matrix4().lookAt(a, b, new T.Vector3(0, 1, 0)).setPosition(mid.x, mid.y + .1, mid.z);
        B.geo(new T.BoxGeometry(.7, 1.5 + (n * 7 + k * 3) % 4 * .08, a.distanceTo(b) + .12), m, [0xc9b98f, 0xbfae86, 0xd3c49c][(n + k) % 3], 'ashlar');
      }
    }
  });
  vines.forEach(([x, z], i) => {
    const y = ground(x, z);
    B.geo(new T.CylinderGeometry(.05, .07, 1.3, 5), new T.Matrix4().makeTranslation(x, y + .6, z), 0x6d5138, 'plaster');
    B.geo(new T.IcosahedronGeometry(.8, 1), new T.Matrix4().makeRotationY(i).scale(new T.Vector3(1.15, .62, .9)).setPosition(x, y + 1.35, z), [0x6d8a3a, 0x5d7a33, 0x7c9444][i % 3], 'plaster');
  });
}
