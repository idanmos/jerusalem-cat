// Free roaming in one neighbourhood: its real alleys and houses, with no course and no clock. The cat goes where the thumb
// points, jumps on what stands by the walls, and beside a wall a jump becomes a climb up to the roof.
// wander.js fills the place, `Roam` moves the cat (in place of Sim), `Free` takes the player's hand (in place of Pilot), `follow` holds the camera.
import {inside, polyIn} from './city.js';
import {clamp, lerp} from './world.js';
import {Sim, turnTo} from './sim.js';

const {sin, cos, abs, hypot, min, max, atan2, floor, sign, PI} = Math;
// a real cat: it runs at 4.8 m/s, jumps a good metre high, and steps over a doorstep. m/s, m/s2; metres
const RUN = 4.8, JUMP = 5.9, G_UP = 13, G_DOWN = 17, R = .13, STEP = .24, CLIMB = 3.6, TALL = 14;
const HASH = 14;

// the height of a roof at a point: flat ones have a low wall around, tiled ones a slope
function roofAt(h, x, z) {
  if (h.tris) {
    for (const [a, b, c] of h.tris) {
      const d = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2]);
      if (abs(d) < 1e-9) continue;
      const u = ((b[2] - c[2]) * (x - c[0]) + (c[0] - b[0]) * (z - c[2])) / d, v = ((c[2] - a[2]) * (x - c[0]) + (a[0] - c[0]) * (z - c[2])) / d;
      if (u >= -.01 && v >= -.01 && u + v <= 1.01) return u * a[1] + v * b[1] + (1 - u - v) * c[1];
    }
  }
  return h.y + (h.para && polyIn(h.p, x, z) < .24 ? h.para : 0);
}

export class Roam extends Sim {
  reset() {
    super.reset();
    const q = this.L.plats[0];
    this.p = [q.x, q.y, q.z]; this.st = 'ground'; this.on = q; this.groundY = q.y; this.climb = null; this.wall = null; this.s = 0; this.time = 0; this.falls = 0; this.ladder = null; this.seg = 0;
  }
  // houses and boxes close to a point, from a coarse net laid over the place at the first look
  around(x, z) {
    if (!this.net) {
      this.net = new Map;
      for (const h of [...this.L.houses, ...this.L.boxes]) {
        if (hypot(h.cx - this.L.bound.x, h.cz - this.L.bound.z) > this.L.bound.r + h.r + 12) continue;
        for (let i = floor((h.cx - h.r - 1) / HASH); i <= floor((h.cx + h.r + 1) / HASH); i++) for (let j = floor((h.cz - h.r - 1) / HASH); j <= floor((h.cz + h.r + 1) / HASH); j++) { const k = i + ',' + j; (this.net.get(k) || this.net.set(k, []).get(k)).push(h); }
      }
    }
    return this.net.get(floor(x / HASH) + ',' + floor(z / HASH)) || [];
  }
  // the highest thing to stand on that is not above `y`
  floor(x, z, y) {
    let best = this.L.ground.at(x, z);
    for (const h of this.around(x, z)) if (h.y - 3 < y && h.y > best - 3 && inside(h.p, x, z)) { const t = roofAt(h, x, z); if ((t <= y || h.tris && h.y < y) && t > best) best = t; }
    return best;
  }
  // is there a house at this point, at this height?
  solid(x, y, z) { return this.around(x, z).some((h) => h.y + (h.para || 0) > y && inside(h.p, x, z)); }
  // pushes the cat out of the walls; answers the last one it touched and the way out of it
  walls(reach = R) {
    const p = this.p;
    let hit = null;
    for (let n = 0; n < 3; n++) {
      let moved = false;
      for (const h of this.around(p[0], p[2])) {
        const top = h.y + (h.para || 0);
        // on the roof itself only its low wall is in the way
        const rim = p[1] > h.y - STEP;
        if (top < p[1] + STEP || hypot(h.cx - p[0], h.cz - p[2]) > h.r + 1) continue;
        const within = inside(h.p, p[0], p[2]);
        let d = 1e9, nx = 0, nz = 0;
        for (let i = 0; i < h.p.length; i++) {
          const [ax, az] = h.p[i], [bx, bz] = h.p[(i + 1) % h.p.length], X = bx - ax, Z = bz - az, t = clamp(((p[0] - ax) * X + (p[2] - az) * Z) / (X * X + Z * Z || 1)), x = p[0] - ax - X * t, z = p[2] - az - Z * t, e = hypot(x, z);
          if (e < d) { d = e; const l = e || 1; [nx, nz] = e > 1e-4 ? [x / l, z / l] : [Z / hypot(X, Z), -X / hypot(X, Z)]; }
        }
        if (within && !rim) { nx = -nx; nz = -nz; }
        const out = within ? rim ? .24 + reach - d : d + reach : reach - d;
        if (out <= 0) continue;
        p[0] += nx * out; p[2] += nz * out;
        moved = true;
        if (!hit || top > hit.top) hit = {h, nx, nz, top};
      }
      if (!moved) break;
    }
    return hit;
  }
  move(dt, inp) {
    const p = this.p, v = this.v, was = this.st;
    this.time += dt;
    const press = inp.press || inp.jump && !this.prevJump;
    this.prevJump = inp.jump; inp.press = false;
    this.buf = press ? .16 : max(0, this.buf - dt);
    let m = min(1, hypot(inp.x, inp.z));
    const wx = m ? inp.x / hypot(inp.x, inp.z) : 0, wz = m ? inp.z / hypot(inp.x, inp.z) : 0;
    this.climbing = !!this.climb;
    if (this.climb) return this.scale(dt, m, wx, wz, press);
    // run
    const ground = this.st === 'ground', top = RUN * m * (this.gliding ? 1.15 : 1), a = min(1, dt * (ground ? m ? 9 : 11 : 4));
    v[0] += (wx * top - v[0]) * a; v[2] += (wz * top - v[2]) * a;
    const speed = hypot(v[0], v[2]);
    if (speed > .5) this.face = turnTo(this.face, atan2(-v[0], -v[2]), (ground ? 9 : 5) * dt);
    this.s += speed * dt;
    // jump; beside a wall it becomes a climb, in the air it opens the cape
    this.coyote = ground ? .12 : max(0, this.coyote - dt);
    const w = this.wall, facing = w && m > .2 && -(wx * w.nx + wz * w.nz) > .35;
    if (this.buf > 0 && facing && w.top - p[1] > .8 && w.top - p[1] < TALL) { this.buf = 0; this.climb = w; this.gliding = false; this.st = 'air'; this.ev('jump', {n: 1}); return; }
    if (this.buf > 0 && this.coyote > 0) { this.buf = this.coyote = 0; v[1] = JUMP; this.st = 'air'; this.on = null; this.up = p[1]; this.ev('jump', {n: 1}); }
    else if (press && this.st === 'air' && !this.gliding && p[1] - this.floor(p[0], p[2], p[1] + .1) > .7) { this.gliding = true; this.ev('glide'); }
    if (this.st === 'air') {
      v[1] -= (v[1] > 0 ? inp.jump ? G_UP : G_UP * 1.35 : G_DOWN) * dt;
      if (this.gliding) v[1] = max(v[1], lerp(v[1], -2.3, min(1, dt * 8)));
      v[1] = max(v[1], -16);
    }
    // the edge of the place: the closer to it, the slower outwards
    const B = this.L.bound, ox = p[0] - B.x, oz = p[2] - B.z, od = hypot(ox, oz) || 1, out = (v[0] * ox + v[2] * oz) / od;
    if (out > 0) { const k = 1 - clamp((B.r - od) / 4); v[0] -= ox / od * out * k; v[2] -= oz / od * out * k; }
    p[0] += v[0] * dt; p[2] += v[2] * dt; p[1] += v[1] * dt;
    this.wall = this.walls();
    if (this.wall) { const {nx, nz} = this.wall, into = v[0] * nx + v[2] * nz; if (into < 0) { v[0] -= nx * into; v[2] -= nz * into; } }
    for (const f of this.things(p[0], p[2])) { const x = p[0] - f.x, z = p[2] - f.z, d = hypot(x, z) || 1, o = f.r + R - d; if (o > 0 && p[1] > f.y - .5 && p[1] < f.y + 1.3) { p[0] += x / d * o; p[2] += z / d * o; } }
    this.blocked = this.wall && speed < .4 && m > .5;
    // the floor
    const y = this.groundY = this.floor(p[0], p[2], p[1] + STEP);
    if (this.st === 'ground') {
      if (y < p[1] - STEP) { this.st = 'air'; this.on = null; v[1] = 0; } else { p[1] = lerp(p[1], y, min(1, dt * 18)); v[1] = 0; }
    } else if (v[1] <= 0 && p[1] <= y + .02) {
      this.ev('land', {v: -v[1]});
      p[1] = max(p[1], lerp(p[1], y, .4)); v[1] = 0; this.st = 'ground'; this.on = this.L.plats[0]; this.gliding = false;
    }
  }
  // up a wall, paw over paw. Letting go or another press jumps off it
  scale(dt, m, wx, wz, press) {
    const p = this.p, v = this.v, {nx, nz, top, h} = this.climb;
    this.face = turnTo(this.face, atan2(nx, nz), 14 * dt);
    if (press && m && wx * nx + wz * nz > -.2 || m > .3 && wx * nx + wz * nz > .5) { this.climb = null; this.wall = null; v[0] = nx * 2.6; v[1] = 3.6; v[2] = nz * 2.6; this.ev('jump', {n: 1}); return; }
    v[0] = v[2] = 0; v[1] = CLIMB;
    p[1] += CLIMB * dt;
    this.s += CLIMB * dt;
    if (p[1] > top - .15) { this.climb = null; this.wall = null; v[0] = -nx * 2; v[1] = 3.4; v[2] = -nz * 2; this.gliding = false; }
    this.groundY = p[1];
  }
  track() {}
  // what stands on the roofs: boilers, masts, dishes
  things(x, z) {
    this.solids ||= this.L.fx.filter((f) => f.t === 'solid');
    return this.solids.filter((f) => abs(f.x - x) < 2 && abs(f.z - z) < 2);
  }
  // where the dove flies: towards the closest kitten that is still out, otherwise ahead of the cat
  along(s) {
    const p = this.p, far = s - this.s, kit = this.L.items.filter((o) => o.t === 'kit' && !o.got).sort((a, b) => hypot(a.x - p[0], a.z - p[2]) - hypot(b.x - p[0], b.z - p[2]))[0];
    let x = p[0] - sin(this.face) * far, z = p[2] - cos(this.face) * far, y = p[1];
    if (kit) { const d = hypot(kit.x - p[0], kit.z - p[2]) || 1, k = min(1, far / d); x = lerp(p[0], kit.x, k); z = lerp(p[2], kit.z, k); y = lerp(p[1], kit.y, k); }
    return [x, max(y, this.floor(x, z, p[1] + 9)) - 1.6, z];
  }
}

// the player's hand: where the thumb points on the screen is where the cat goes
export class Free {
  constructor(view) { this.view = view; this.lane = 0; this.side = null; this.waiting = false; }
  step() {}
  restart() {}
  steer(x, z) { const s = sin(this.view.yaw), c = cos(this.view.yaw); return {x: x * c + z * s, z: z * c - x * s}; }
}

// The camera: behind the cat, turning after it without hurry, closer where a house is in the way. `view` keeps its state
// `small` is how small the cat is: the camera comes as much closer, so that it looks the same on the screen and the houses look large
export function follow(view, sim, dt, snap, tall, small) {
  const p = sim.p, speed = hypot(sim.v[0], sim.v[2]), k = (r) => snap ? 1 : 1 - Math.exp(-dt * r);
  if (snap) { view.yaw = sim.face; view.pit = .34; view.y = p[1]; view.held = 0; view.turn = 0; view.D = 5.6 * small; }
  const {pit} = view, y = view.y + 1.25 * small, far = (lerp(6.2, 7.3, tall) + (sim.gliding ? 1.8 : 0)) * small;
  // how far behind the cat there is air, looking from `yaw`
  const room = (yaw) => { for (let t = .12; t <= far + .15; t += .1) if (sim.solid(p[0] + sin(yaw) * cos(pit) * t, y + sin(pit) * t, p[2] + cos(yaw) * cos(pit) * t)) return max(.1, t - .22); return far; };
  view.held = max(0, (view.held || 0) - dt); // after a finger has turned it, it waits a moment
  let free = room(view.yaw), want = 0;
  if (view.held <= 0) {
    const d = (sim.face - view.yaw + PI * 5) % (2 * PI) - PI;
    want = sin(d) * (abs(d) > 2.7 ? .2 : 1) * clamp(speed / 3.6) * 1.5;
    // a wall right behind it: it swings slowly to the side with more air
    if (free < 2.6 * small) { const l = room(view.yaw + .7), r = room(view.yaw - .7); if (max(l, r) > free) want = want * .3 + (abs(l - r) < .2 ? sign(view.turn || 1) : sign(l - r)) * (2.6 - free / small) * .8; }
  }
  view.turn = lerp(view.turn || 0, want, k(4));
  if (abs(view.turn * dt) > 1e-4) { view.yaw += view.turn * dt; free = room(view.yaw); }
  view.y = lerp(view.y, p[1], k(sim.st === 'air' && !sim.climbing ? 3.2 : 7));
  view.D = min(free + .06, lerp(view.D, free, k(free < view.D ? 14 : 1.8))); // never into the wall itself
  const s = sin(view.yaw) * cos(pit), c = cos(view.yaw) * cos(pit), lift = clamp((far - view.D) / far) * .9 * small; // close to a wall it looks from higher up
  view.pos.set(p[0] + s * view.D, max(y + sin(pit) * view.D + lift, sim.L.ground.at(p[0] + s * view.D, p[2] + c * view.D) + .16), p[2] + c * view.D);
  view.look.set(p[0] - sin(view.yaw) * 1.2 * small, view.y + .85 * small, p[2] - cos(view.yaw) * 1.2 * small);
}
