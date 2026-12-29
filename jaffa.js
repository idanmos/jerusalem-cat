// Jaffa Street: the Generali building with its winged lion, the cathedral of the Russian Compound, and City Hall.
// Outlines are those of the map. From written sources: five and six floors, the prow at the corner, rough stone and arches
// below, smooth stone with bands above, the lion with its book; white walls, eight steeples with gold crosses and grey
// domes; six floors in rows of red and white stone behind blue-grey gratings. Heights and the finer shapes are estimates.
import * as T from './three.js';
import {kit, STONE, PALE, WHITE, DARK, GOLD} from './landmark.js';

const {PI, sin, cos, hypot, atan2} = Math, DOME = 0x8b969a, RED = 0xd3a892, GRATE = 0x6f8796;

export function jaffa(B, ground, outline) {
  const {site, layer, windows} = kit(B, ground), low = (line) => Math.min(...line.map(([x, z]) => ground(x, z)));
  // rows of square windows along every wall long enough to have them
  const panes = (line, up, w, h, step, color = DARK, frame = null) => line.forEach(([x0, z0], i) => {
    const [x1, z1] = line[(i + 1) % line.length], long = hypot(x1 - x0, z1 - z0), n = Math.floor(long / step), yaw = atan2(z1 - z0, x0 - x1);
    for (let k = 0; k < n; k++) {
      const t = (k + .5) / n, on = (out) => new T.Matrix4().makeRotationY(yaw).setPosition(x0 + (x1 - x0) * t + sin(yaw) * out, up, z0 + (z1 - z0) * t + cos(yaw) * out);
      if (frame) B.geo(new T.PlaneGeometry(w + .4, h + .4), on(.04), frame, 'plaster');
      B.geo(new T.PlaneGeometry(w, h), on(.07), color, 'plain');
    }
  });

  { // Generali
    const line = outline.generali, base = low(line), top = base + 21.5;
    layer(line, base - 1, base + 5, 0xd2bf98, 'block');
    windows(line, base + 2, 2, 2.6, 4.2);
    layer(line, base + 5, top, STONE); layer(line, top - .1, top + .5, PALE, 'plaster', .5);
    for (let f = 0; f < 5; f++) { const y = base + 5.3 + f * 3.25; layer(line, y - .15, y + .15, PALE, 'plaster', .15); panes(line, y + 1.75, 1.15, 1.8, 3.4, DARK, PALE); }
    // the prow looks up the street, to Zion Square
    lion(845, 469, base + 21.8, atan2(845 - 862, 469 - 489));
  }
  function lion(x, z, y, yaw) {
    const M = new T.Matrix4().makeRotationY(yaw).setPosition(x, y, z), C = 0xe9dcbd;
    const put = (g, px, py, pz, rx = 0, ry = 0, rz = 0) => B.geo(g, new T.Matrix4().makeRotationFromEuler(new T.Euler(rx, ry, rz)).setPosition(px, py, pz).premultiply(M), C, 'plaster');
    const ball = (px, py, pz, a, b, c) => put(new T.SphereGeometry(1, 16, 12).scale(a, b, c), px, py, pz), limb = (px, py, pz, r, h, rx = 0) => put(new T.CylinderGeometry(r, r * .8, h, 10), px, py, pz, rx);
    put(new T.BoxGeometry(2.6, 1.3, 5.6), 0, .65, 0);
    ball(0, 2.9, -.3, .78, .85, 1.9); ball(0, 3.2, 1.2, .85, 1, .95); // body and chest
    ball(0, 4.3, 1.7, .95, 1.05, .8); ball(0, 4.4, 2.2, .55, .6, .6); ball(0, 4.2, 2.7, .3, .27, .32); // mane, head, muzzle
    for (const s of [-1, 1]) {
      ball(s * .45, 5, 2, .17, .2, .12);
      limb(s * .5, 1.95, -1.6, .3, 1.4); ball(s * .5, 2.5, -1.4, .4, .75, .7); ball(s * .5, 1.42, -1.35, .28, .17, .42);
    }
    limb(.5, 2.1, 1.5, .27, 1.7); ball(.5, 1.42, 1.75, .27, .17, .4);
    limb(-.5, 2.6, 2, .26, 1.3, -.9); // the paw that holds the open book
    for (const s of [-1, 1]) put(new T.BoxGeometry(.95, 1.35, .18), -.45 + s * .45, 2, 2.75, -.25, s * .22, 0);
    limb(0, 3.35, -2.3, .13, 1.7, -.5); ball(0, 4.15, -2.75, .22, .34, .22);
    const wing = new T.Shape([[0, 0], [.5, 1.3], [-.2, 2.5], [-1.7, 3.3], [-1.55, 2.7], [-2.3, 2.6], [-2, 2.05], [-2.6, 1.8], [-2.15, 1.35], [-2.5, 1], [-1.6, .35]].map((q) => new T.Vector2(...q)));
    for (const s of [-1, 1]) put(new T.ExtrudeGeometry(wing, {depth: .2, bevelEnabled: false}).rotateY(-PI / 2), s * .75 + .1, 3.3, .7, 0, 0, -s * .3);
  }

  { // the Russian cathedral
    const line = outline.trinity, base = low(line), top = base + 11;
    layer(line, base - 1, base + 1.6, PALE); layer(line, base + 1.6, top, WHITE, 'plaster'); for (const y of [5.8, 11]) layer(line, base + y, base + y + .35, PALE, 'plaster', .3);
    windows(line, base + 3, 1, 2, 4.2); windows(line, base + 7.8, 1, 2, 4.2);
    const {box, drum, lathe, arch, cross} = site(967, 360, .46, base - ground(967, 360));
    const steeple = (px, pz, r, tall, up = 11) => { // eight-sided, a low grey dome, a small cupola with its cross
      drum(px, up, pz, r, r, tall, WHITE, 'plaster', 8); drum(px, up + tall - .1, pz, r * 1.1, r * 1.1, .4, PALE, 'plaster', 8);
      for (let i = 0; i < 8; i++) arch(px, up + tall * .32, pz, i * PI / 4 + PI / 8, r * .93 + .03, r * .3, tall * .36);
      lathe(px, up + tall + .3, pz, [[r * 1.02, 0], [r * .96, r * .4], [r * .72, r * .78], [r * .36, r * 1.02], [r * .2, r * 1.1], [r * .2, r * 1.45]], DOME, 'bronze');
      lathe(px, up + tall + .3 + r * 1.45, pz, [[r * .24, 0], [r * .27, r * .14], [r * .14, r * .34], [.02, r * .5]], DOME, 'bronze', 14);
      cross(px, up + tall + .3 + r * 1.85, pz, Math.max(.8, r * .3));
    };
    box(0, 10, 0, 13, 4, 13, WHITE, 'plaster');
    steeple(0, 0, 5.2, 6, 14);
    for (const px of [-7.4, 7.4]) for (const pz of [-6.4, 6.4]) steeple(px, pz, 2.3, 7.5);
    for (const pz of [-5.6, 5.6]) steeple(-17.5, pz, 2.1, 6);
    steeple(16, 0, 2.6, 3.4);
  }

  { // City Hall
    const line = outline.hall, base = low(line), FLOOR = 3.7, ROW = FLOOR / 4;
    for (let i = 0; i < 24; i++) layer(line, base + (i ? i * ROW : -1), base + (i + 1) * ROW, i % 2 ? RED : PALE);
    for (let f = 0; f < 6; f++) panes(line, base + f * FLOOR + 2, 1.9, 2, 3.9, f ? GRATE : DARK, PALE);
    layer(line, base + 6 * FLOOR - .1, base + 6 * FLOOR + .5, PALE, 'plaster', .4);
  }
}
