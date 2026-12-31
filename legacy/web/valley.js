// Gazelle Valley: the fence that keeps dogs and jackals out, on its line in the map, and the wooden bridge to the made island.
// The island and the bridge are known from written sources; their place in the big lake is an estimate.
import * as T from './three.js';

const {hypot, atan2, round, sin, cos, PI} = Math;
const POST = 0x6f7a6c, WIRE = 0x8d978a, WOOD = 0xa57f58, RAIL = 0x86633f;

export function valley(B, ground, {fence, gates, bridge}) {
  const box = (w, h, d, x, y, z, yaw, color, kind, tip = 0) => B.geo(new T.BoxGeometry(w, h, d), new T.Matrix4().makeRotationY(yaw).multiply(new T.Matrix4().makeRotationX(tip)).setPosition(x, y, z), color, kind);

  fence.forEach(([x0, z0], i) => {
    const [x1, z1] = fence[(i + 1) % fence.length], long = hypot(x1 - x0, z1 - z0), n = Math.max(1, round(long / 5)), yaw = atan2(x1 - x0, z1 - z0);
    for (let k = 0; k < n; k++) {
      const at = (t) => { const x = x0 + (x1 - x0) * t, z = z0 + (z1 - z0) * t; return [x, ground(x, z), z]; }, a = at(k / n), b = at((k + 1) / n), mid = [0, 1, 2].map((j) => (a[j] + b[j]) / 2);
      if (gates.some(([x, z]) => hypot(mid[0] - x, mid[2] - z) < 4)) continue;
      box(.09, 2.3, .09, a[0], a[1] + 1.05, a[2], yaw, POST, 'paint');
      for (const up of [.25, 1.1, 2.1]) box(.03, .03, hypot(long / n, b[1] - a[1]), mid[0], mid[1] + up, mid[2], yaw, WIRE, 'paint', -atan2(b[1] - a[1], long / n));
    }
  });

  { // planks from the shore to the island, a rail on both sides
    const [[x0, z0], [x1, z1]] = bridge, long = hypot(x1 - x0, z1 - z0), yaw = atan2(x1 - x0, z1 - z0), y0 = ground(x0, z0) + .25, y1 = ground(x1, z1) + .25, n = round(long / .5);
    const at = (t, side) => [x0 + (x1 - x0) * t + cos(yaw) * side, y0 + (y1 - y0) * t + sin(t * PI) * .5, z0 + (z1 - z0) * t - sin(yaw) * side];
    for (let k = 0; k < n; k++) { const [x, y, z] = at((k + .5) / n, 0); box(2.2, .08, .46, x, y, z, yaw, k % 3 ? WOOD : RAIL, 'wood'); }
    const m = round(long / 2.5);
    for (const s of [-1.05, 1.05]) for (let k = 0; k <= m; k++) {
      const a = at(k / m, s); box(.12, 3.4, .12, a[0], a[1] - .6, a[2], yaw, RAIL, 'wood');
      if (k < m) { const b = at((k + 1) / m, s); for (const up of [.55, 1.05]) box(.07, .07, hypot(long / m, b[1] - a[1]), (a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + up, (a[2] + b[2]) / 2, yaw, RAIL, 'wood', -atan2(b[1] - a[1], long / m)); }
    }
  }
}
