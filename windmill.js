// Montefiore's windmill in Yemin Moshe, as it stands since it was restored: a stone tower, a white cap and four sails that turn.
import * as T from './three.js';

const {PI, sin, cos} = Math;
const AT = [1088, 1473], TALL = 14.5, FACING = PI * .62;   // the sails look over the valley, to the walls
const STONE = 0xe9d8b2, WHITE = 0xf4f1e8, WOOD = 0xece6d8, DARK = 0x2b2822;

export function windmill(B, ground, Bins, M) {
  const [x, z] = AT, y = ground(x, z), here = new T.Matrix4().makeRotationY(FACING).setPosition(x, y, z);
  const put = (bins, geo, px, py, pz, color, kind, turn = new T.Matrix4()) => bins.geo(geo, turn.clone().setPosition(px, py, pz).premultiply(bins === B ? here : new T.Matrix4()), color, kind);
  put(B, new T.CylinderGeometry(4.1, 6, TALL + 2, 28), 0, TALL / 2 - 1, 0, STONE, 'ashlar');
  for (const [up, r] of [[TALL, 4.35], [TALL * .5, 5.2]]) put(B, new T.CylinderGeometry(r, r, .35, 28), 0, up, 0, 0xf4e8cc, 'plaster');
  put(B, new T.SphereGeometry(4.05, 26, 10, 0, 2 * PI, 0, PI / 2), 0, TALL + .15, 0, WHITE, 'paint', new T.Matrix4().makeScale(1, .95, 1));
  for (const a of [0, PI / 2, PI, -PI / 2]) for (const [up, out] of [[3.4, 5.42], [10, 4.66]]) put(B, new T.BoxGeometry(1.05, 1.7, .3), sin(a) * out, up, cos(a) * out, DARK, 'plain', new T.Matrix4().makeRotationY(a));
  put(B, new T.CylinderGeometry(.34, .34, 3, 12), 0, TALL + 1.5, 4.6, 0x5a4a3a, 'plain', new T.Matrix4().makeRotationX(PI / 2));

  // the house at its foot
  for (const [w, h, d, up, color] of [[13, 4.4, 15, 0, STONE], [13.4, .3, 15.4, 4.4, 0xf4e8cc]]) B.geo(new T.BoxGeometry(w, h, d), new T.Matrix4().makeTranslation(x + 10.5, y + up + h / 2, z), color, 'ashlar');

  const own = new Bins, sails = new T.Group();
  for (let i = 0; i < 4; i++) {
    const spin = new T.Matrix4().makeRotationZ(i * PI / 2), arm = (geo, px, py, pz, color, kind) => own.geo(geo, new T.Matrix4().makeTranslation(px, py, pz).premultiply(spin), color, kind);
    arm(new T.BoxGeometry(.26, 10.4, .22), 0, 5.2, 0, WHITE, 'paint');
    for (let k = 0; k < 13; k++) arm(new T.BoxGeometry(2, .5, .05), 1.05, 2.5 + k * .6, .02, WOOD, 'paint');
    for (const s of [.08, 2.02]) arm(new T.BoxGeometry(.09, 7.9, .12), s, 6.1, .03, WHITE, 'paint');
  }
  own.geo(new T.SphereGeometry(.5, 14, 10), new T.Matrix4(), 0xc9bfa8, 'paint');
  sails.add(own.mesh(M, true));
  sails.name = 'sails';
  sails.position.set(0, TALL + 1.5, 6.2).applyMatrix4(here);
  sails.rotation.y = FACING;
  return sails;
}
