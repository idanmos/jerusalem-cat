// Ein Karem: the bell tower of St John in the middle of the village, Mary's Spring with its small minaret, the Church of
// the Visitation, and the golden domes of the Russian cathedral above them all. Places and outlines are those of the map;
// heights and details are estimates.
import * as T from './three.js';
import {kit, STONE, PALE, WHITE, DARK, SLATE, TILE, GOLD} from './landmark.js';

const {PI, sin, cos} = Math;

// `outline` holds the true outlines of the three old buildings
export function karem(B, ground, outline) {
  const {site, mass, windows, each} = kit(B, ground);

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
    const {box, arch, cross, drum} = site(x, z, turn, 5), LONG = 25, WIDE = 13, HIGH = 9;
    box(0, 0, 0, WIDE, HIGH, LONG, PALE);
    for (const s of [-1, 1]) for (let i = -2; i <= 2; i++) arch(0, 3.6, i * 4.6, s * PI / 2, WIDE / 2 + .04, 1.2, 2.8);
    const roof = new T.CylinderGeometry(.01, WIDE / Math.SQRT2 + .5, 4, 4, 1).rotateY(PI / 4).scale(1, 1, (LONG + 1) / (WIDE + 1));
    B.geo(roof, new T.Matrix4().makeRotationY(turn).setPosition(x, top + HIGH + 2, z), TILE, 'plaster');
    const front = -LONG / 2; // the front looks north, to the stairs that come up from the spring
    box(0, 0, front - .3, WIDE + .4, HIGH + .6, .8, WHITE);
    box(0, 3.6, front - .75, 7.4, 4.6, .12, GOLD, 'plaster');
    box(0, 3.9, front - .82, 6.8, 4, .12, 0x3f7fae, 'plaster');
    for (const [px, h, color] of [[-2, 1.7, 0xd9cfae], [-.6, 2.5, 0x24508c], [.5, 1.9, 0x8d6a45], [2, 2.7, 0xf0e2bd]]) box(px, 3.9, front - .9, .9, h, .1, color, 'plaster');
    for (const px of [-3.6, 0, 3.6]) arch(px, 0, front, PI, .74, 2, 1.9);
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
