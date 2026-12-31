// Mount Scopus: the tower of the campus, the white dome of the old National Library, and the amphitheatre above the desert.
import * as T from './three.js';
import {kit} from './landmark.js';

const {PI, sin, cos, max} = Math;
const STONE = 0xeadcbc, PALE = 0xf3e9d2, DARK = 0x2c3136;
export const TOWER = [3202, -905], LIBRARY = [3049, -829], STAGE = [3262, -786];

export function scopus(B, ground) {
  const put = (geo, x, y, z, color, kind = 'ashlar', turn = 0) => B.geo(geo, new T.Matrix4().makeRotationY(turn).setPosition(x, y, z), color, kind);
  const box = (x, y, z, w, h, d, color, kind, turn) => put(new T.BoxGeometry(w, h, d), x, y + h / 2, z, color, kind, turn);

  { // the tower, 55 metres of stone with narrow slits, wider at its head
    const [x, z] = TOWER, y = ground(x, z) - 1, turn = .7, at = (a, b) => [x + a * cos(turn) + b * sin(turn), z - a * sin(turn) + b * cos(turn)];
    box(x, y, z, 9, 46, 9, STONE, 'ashlar', turn);
    box(x, y + 44, z, 11, 9.5, 11, PALE, 'ashlar', turn);
    box(x, y + 53.5, z, 8, 2.5, 8, STONE, 'ashlar', turn);
    for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const slit = (off, up, h, out) => { const [px, pz] = at(a * out + b * off, b * out + a * off); box(px, y + up, pz, a ? .12 : 1, h, a ? 1 : .12, DARK, 'bronze', turn); };
      for (const off of [-2.2, 2.2]) slit(off, 8, 32, 4.52);
      for (const off of [-3.4, 0, 3.4]) slit(off, 46, 5.4, 5.52);
    }
  }
  { // the dome over the reading room, on a drum with small windows
    const [x, z] = LIBRARY, y = ground(x, z) + 10;
    box(x, y - 3, z, 17, 5, 17, STONE, 'ashlar', .7);
    put(new T.CylinderGeometry(7, 7, 3, 32), x, y + 3.3, z, PALE);
    for (let i = 0; i < 16; i++) { const a = i * PI / 8; box(x + cos(a) * 7.02, y + 2.6, z + sin(a) * 7.02, .1, 1.3, .8, DARK, 'bronze', -a); }
    B.geo(new T.SphereGeometry(7.2, 36, 16, 0, 2 * PI, 0, PI / 2), new T.Matrix4().makeScale(1, .82, 1).setPosition(x, y + 4.8, z), 0xf4f1e8, 'plaster');
  }
  { // half rings of stone benches going down the slope, and a stage before the desert in the east
    const [x, z] = STAGE, y = ground(x, z) + .4;
    for (let i = 0; i < 13; i++) {
      const inner = 11 + i * 1.7, ring = new T.RingGeometry(inner, inner + 1.72, 44, 1, PI / 2, PI).rotateX(-PI / 2), up = y + i * .55;
      put(ring, x, up + .5, z, i % 2 ? PALE : STONE, 'plaster');
      put(new T.CylinderGeometry(inner, inner, max(.55, .5), 44, 1, true, PI, PI).scale(-1, 1, 1), x, up + .22, z, STONE);
    }
    box(x + 5, y - 5, z, 9, 5.6, 24, PALE);
    for (let i = -3; i <= 3; i++) if (i) put(new T.CylinderGeometry(.42, .48, 5, 16), x + 9, y + 3.1, z + i * 3, PALE);
    for (const s of [-1, 1]) box(x + 9, y + 5.6, z + s * 6, 1.1, .8, 7.6, PALE);
  }
}

// the Hecht synagogue at the corner of the campus: its outline is from the map, and by written sources one huge window behind the
// ark looks over the Old City. Its height and the shape of its roof are an estimate
export function campus(B, ground, {synagogue}) {
  const {layer, mass} = kit(B, ground), low = Math.min(...synagogue.map(([x, z]) => ground(x, z))), top = low + 11;
  mass(synagogue, top, PALE);
  layer(synagogue, top + .3, top + 2.2, STONE, 'ashlar', -2.6); layer(synagogue, top + 2.1, top + 2.5, PALE, 'plaster', -2.2);
  synagogue.forEach(([x0, z0], i) => {
    const [x1, z1] = synagogue[(i + 1) % synagogue.length], long = Math.hypot(x1 - x0, z1 - z0), yaw = Math.atan2(z1 - z0, x0 - x1);
    if (long < 3 || cos(yaw) * .8 - sin(yaw) * .6 < .55) return; // only the sides that look to the Old City
    const on = (geo, along, up, out, color, kind) => B.geo(geo, new T.Matrix4().makeRotationY(yaw).setPosition((x0 + x1) / 2 - cos(yaw) * along + sin(yaw) * out, up, (z0 + z1) / 2 + sin(yaw) * along + cos(yaw) * out), color, kind);
    on(new T.BoxGeometry(long - .7, 7.6, .1), 0, top - 5, .03, 0x35505e, 'bronze');
    const n = max(2, Math.round(long / 1.5)); for (let k = 0; k <= n; k++) on(new T.BoxGeometry(.12, 7.7, .16), (k / n - .5) * (long - .7), top - 5, .1, PALE, 'paint');
    for (const up of [-8.8, -6.3, -3.7, -1.2]) on(new T.BoxGeometry(long - .6, .14, .16), 0, top + up, .1, PALE, 'paint');
  });
}
