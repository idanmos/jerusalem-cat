// Shops along the tracks: an awning and a sign over every door that looks at the rails, and café tables on the pavement.
import * as T from './three.js';
import {inside, polyIn} from './city.js';

const {hypot, atan2, floor, max, PI} = Math;
const BAY = 4.4, UP = 3.05;
const NAMES = ['קפה', 'מאפייה', 'ספרים', 'פרחים', 'תכשיטים', 'אופטיקה', 'בגדים', 'נעליים', 'פלאפל', 'גלידה', 'מזכרות', 'בית מרקחת', 'שעונים', 'צעצועים', 'מיצים', 'מתנות'];
const BOARD = [['#f3efe4', '#27323a'], ['#22384a', '#f4efe2'], ['#7d2a26', '#f7ecd9'], ['#2f4d3b', '#f3ecd8'], ['#26272a', '#e9c886'], ['#efe6d2', '#8a2f2a']];
const CLOTH = [0x7d2a26, 0x2f4d3b, 0x26384a, 0xe9e0cc, 0x9a5a35, 0x3a3c3e];
const COLS = 2, ROWS = NAMES.length / COLS;

let board; // all the names on one picture
function boards() {
  if (board) return board;
  const c = document.createElement('canvas'), g = c.getContext('2d'), map = new T.CanvasTexture(c), w = 512, h = 96;
  c.width = w * COLS; c.height = h * ROWS;
  map.colorSpace = T.SRGBColorSpace; map.anisotropy = 8;
  const draw = () => {
    NAMES.forEach((name, i) => {
      const x = i % COLS * w, y = floor(i / COLS) * h, [back, ink] = BOARD[i * 5 % BOARD.length];
      g.fillStyle = back; g.fillRect(x, y, w, h);
      g.fillStyle = ink; g.font = '700 62px Fredoka'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.direction = 'rtl';
      g.fillText(name, x + w / 2, y + h / 2 + 4);
    });
    map.needsUpdate = true;
  };
  draw();
  document.fonts?.load('700 40px Fredoka', 'א').then(draw).catch(() => {});
  return board = new T.MeshStandardMaterial({map, roughness: .6});
}

// the walls that look at a track, cut into bays as wide as a shop
function bays(houses, tracks) {
  const out = [];
  for (const h of houses) h.p.forEach((a, i) => {
    const b = h.p[(i + 1) % h.p.length], l = hypot(b[0] - a[0], b[1] - a[1]), n = floor(l / BAY);
    if (!n || h.y - h.lo < 4.6) return;
    let nx = (b[1] - a[1]) / l, nz = (a[0] - b[0]) / l;
    if (inside(h.p, (a[0] + b[0]) / 2 + nx * .3, (a[1] + b[1]) / 2 + nz * .3)) { nx = -nx; nz = -nz; }
    for (let k = 0; k < n; k++) {
      const t = (k + .5) / n, x = a[0] + (b[0] - a[0]) * t, z = a[1] + (b[1] - a[1]) * t;
      const far = Math.min(...tracks.map((track) => { const q = track.at(track.near(x, z)), d = hypot(q.x - x, q.z - z); return ((q.x - x) * nx + (q.z - z) * nz) / d > .6 ? d : 1e9; }));
      if (far < 3.6 || far > 17) continue;
      const fx = x + nx * 1.5, fz = z + nz * 1.5;
      if (houses.some((o) => o !== h && hypot(o.cx - fx, o.cz - fz) < o.r + 1 && (inside(o.p, fx, fz) || polyIn(o.p, fx, fz) < .4))) continue;
      out.push({x, z, nx, nz, far, wide: l / n, yaw: atan2(nx, nz)});
    }
  });
  return out;
}

const shape = {box: new T.BoxGeometry(1, 1, 1), pole: new T.CylinderGeometry(.03, .03, 2.5, 6), top: new T.CylinderGeometry(.36, .36, .04, 14), leg: new T.CylinderGeometry(.03, .16, .74, 8), shade: new T.ConeGeometry(1.35, .42, 8, 1, true)};

// `bins(x, z)` collects still things of that part of the city, `scatter` draws ready models. Answers {mesh, tables}
export function storefronts(houses, tracks, bins, ground, model, r) {
  const at = new T.Matrix4(), one = new T.Matrix4(), pos = [], nor = [], uv = [], tables = [];
  for (const q of bays(houses, tracks)) {
    if (r() < .22) continue;
    const y = max(ground(q.x, q.z), ground(q.x + q.nx, q.z + q.nz)), out = bins(q.x, q.z), w = q.wide - .5, id = floor(r() * NAMES.length);
    at.makeRotationY(q.yaw).setPosition(q.x, y, q.z);
    const put = (g, color, kind, x, h, z, sx = 1, sy = 1, sz = 1, rx = 0) => out.geo(g, one.makeRotationX(rx).scale(new T.Vector3(sx, sy, sz)).setPosition(x, h, z).premultiply(at), color, kind);
    // the sign: a board, and a face with the name
    put(shape.box, 0x4a4742, 'plain', 0, UP + .42, .05, w, .56, .1);
    const u = id % COLS / COLS, v = 1 - floor(id / COLS) / ROWS, half = Math.min(w / 2, 1.5), corner = (x, h, a, b) => { const p = new T.Vector3(x, UP + .42 + h, .106).applyMatrix4(at); pos.push(p.x, p.y, p.z); nor.push(q.nx, 0, q.nz); uv.push(u + a / COLS, v - b / ROWS); };
    const A = [-half, -.26, 0, 1], B = [half, -.26, 1, 1], C = [half, .26, 1, 0], D = [-half, .26, 0, 0];
    for (const p of [A, B, C, A, C, D]) corner(...p);
    // the awning, with a short edge that hangs down
    if (r() < .7) {
      const color = CLOTH[floor(r() * CLOTH.length)], deep = 1.25, tilt = .34;
      put(shape.box, color, 'linen', 0, UP - .16, deep / 2, w, .03, deep / Math.cos(tilt), tilt);
      put(shape.box, color, 'linen', 0, UP - .47, deep, w, .2, .025);
    }
    // a café has tables outside, when there is room for them beside the rails
    if ((id === 0 || r() < .1) && q.far > 6.4) for (const s of [-1, 1]) {
      const x = s * w * .27, z = 2.35;
      put(shape.leg, 0x2e3133, 'paint', x, .37, z); put(shape.top, 0xe8e2d4, 'paint', x, .76, z);
      put(shape.pole, 0xb9a27c, 'wood', x, 1.25, z); put(shape.shade, id % 2 ? 0x2f4d3b : 0xefe6d2, 'linen', x, 2.42, z);
      for (const side of [-1, 1]) { const p = new T.Vector3(x + side * .72, 0, z).applyMatrix4(at); model('chair', p.x, y, p.z, q.yaw + side * PI / 2 + (r() - .5) * .5); }
      const p = new T.Vector3(x, 0, z).applyMatrix4(at);
      tables.push([p.x, p.z]);
    }
  }
  if (!pos.length) return {tables};
  const g = new T.BufferGeometry();
  g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('normal', new T.Float32BufferAttribute(nor, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2));
  return {mesh: Object.assign(new T.Mesh(g, boards()), {receiveShadow: true}), tables};
}
