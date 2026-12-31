// Beside the market, on Jaffa Street: Zoharei Chama, the sundial house. The place is that of the map. From written sources:
// four floors of stone and a wooden attic, on the fourth a half circle of five metres with its hours, a clock on either
// side. Colours, windows and the height of the floors are estimates.
import * as T from './three.js';
import {kit, STONE, PALE, WHITE, DARK, SLATE} from './landmark.js';

const {PI, sin, cos, atan2, hypot} = Math, WOOD = 0x7b5637, FLOOR = 4;

export function market(B, ground, outline) {
  const {site, layer} = kit(B, ground), line = outline.sun, base = Math.min(...line.map(([x, z]) => ground(x, z)));
  layer(line, base - 1, base + 4 * FLOOR, STONE);
  layer(line, base + 4 * FLOOR - .1, base + 4 * FLOOR + .4, PALE, 'plaster', .3);
  // the front looks south, over the street
  const [ax, az, bx, bz] = [34, -110, 43, -107], x = (ax + bx) / 2, z = (az + bz) / 2, yaw = atan2(az - bz, bx - ax), wide = hypot(bx - ax, bz - az);
  const {box, arch} = site(x, z, yaw, base - ground(x, z));
  for (let f = 1; f < 4; f++) box(0, f * FLOOR - .15, .05, wide, .3, .25, PALE, 'plaster');
  for (let f = 0; f < 3; f++) for (const px of [-3, 0, 3]) arch(px, f * FLOOR + (f ? 1 : 0), .06, 0, 0, f ? 1.1 : 1.9, f ? 1.8 : 2.3);
  // the attic
  box(0, 4 * FLOOR + .4, -4.5, wide - 1.4, 2.6, 7, WOOD, 'wood');
  box(0, 4 * FLOOR + 3, -4.5, wide - .6, .25, 7.8, SLATE, 'bronze');
  for (const px of [-2.6, 0, 2.6]) box(px, 4 * FLOOR + 1, -1, 1.1, 1.2, .1, DARK, 'plain');
  // the sundial: the rod in the middle of the flat side, the hours around below it
  const face = (geo, px, up, out, color, kind = 'plaster') => B.geo(geo, new T.Matrix4().makeRotationY(yaw).setPosition(x + cos(yaw) * px + sin(yaw) * out, base + up, z - sin(yaw) * px + cos(yaw) * out), color, kind);
  const TOP = 3 * FLOOR + 3.3, R = 2.5;
  face(new T.CircleGeometry(R + .14, 40, PI, PI), 0, TOP, .2, SLATE);
  face(new T.CircleGeometry(R, 40, PI, PI), 0, TOP, .22, WHITE);
  box(0, TOP, .1, 2 * R + .5, .22, .3, PALE, 'plaster');
  for (let i = 0; i <= 48; i++) { // hours, halves and quarters
    const a = PI + i / 48 * PI, hour = i % 4 === 0, long = hour ? .75 : i % 2 ? .2 : .36, r = R - .12 - long / 2;
    face(new T.PlaneGeometry(long, hour ? .09 : .045).rotateZ(a).translate(cos(a) * r, sin(a) * r, 0), 0, TOP, .24, DARK, 'plain');
  }
  face(new T.CylinderGeometry(.045, .045, 1.5, 8).rotateX(PI / 2), 0, TOP - .1, .95, SLATE, 'bronze');
  for (const px of [-3.75, 3.75]) {
    face(new T.CircleGeometry(.68, 28), px, TOP - 1, .2, SLATE); face(new T.CircleGeometry(.58, 28), px, TOP - 1, .22, WHITE);
    for (const [a, long] of [[px > 0 ? .5 : 1.3, .34], [px > 0 ? 2.2 : 3.6, .48]]) face(new T.PlaneGeometry(.07, long).translate(0, long / 2, 0).rotateZ(-a), px, TOP - 1, .24, DARK, 'plain');
  }
}
