// waterbirds.mjs : the birds of the lakes in Gazelle Valley, made from numbers -> Data/Places/waterbirds.things
//   node ios/tools/waterbirds.mjs
// Ferruginous duck, drake and hen (about 40 cm), and coot (37 cm). Each is a body that floats (0 is the water), a head that turns on its neck, a folded and an open wing.
import {write} from './things.mjs';
const {sin, cos, PI, hypot, max, min, abs} = Math, mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t), step = (a, b, v) => { const t = max(0, min(1, (v - a) / (b - a))); return t * t * (3 - 2 * t); };
const NECK = [0, .075, -.11]; // as in WaterBirds.swift
let seed = 3; const chance = () => (seed = (seed * 16807) % 2147483647) / 2147483647;

const heap = (name) => ({name, p: [], n: [], uv: [], c: [], e: [], ix: []});
/// A skin over rings: each [z, height of its middle, half width, up, down], from the breast to the tail
function loft(to, rings, paint, sides = 18, from = [0, 0, 0]) {
  const first = to.p.length, fine = [];
  for (let i = 0; i < rings.length - 1; i++) for (let k = 0; k < 4; k++) { // soft between the rings (Catmull-Rom)
    const t = k / 4, at = (j) => rings[max(0, min(rings.length - 1, j))], [a, b, c, d] = [at(i - 1), at(i), at(i + 1), at(i + 2)];
    fine.push(b.map((_, q) => .5 * (2 * b[q] + (c[q] - a[q]) * t + (2 * a[q] - 5 * b[q] + 4 * c[q] - d[q]) * t * t + (3 * b[q] - a[q] - 3 * c[q] + d[q]) * t * t * t)));
  }
  fine.push(rings.at(-1));
  fine.forEach(([z, y, w, up, down]) => { for (let s = 0; s < sides; s++) { const a = s / sides * 2 * PI, x = sin(a) * max(w, 1e-4), h = cos(a) * max(cos(a) > 0 ? up : down, 1e-4); to.p.push([x + from[0], y + h + from[1], z + from[2]]); } });
  const n = Array.from({length: fine.length * sides}, () => [0, 0, 0]);
  for (let i = 0; i < fine.length - 1; i++) for (let s = 0; s < sides; s++) {
    const a = i * sides + s, b = i * sides + (s + 1) % sides, c = a + sides, d = b + sides;
    for (const f of [[a, c, b], [b, c, d]]) {
      const [p, q, r] = f.map((k) => to.p[first + k]), u = q.map((v, k) => v - p[k]), v = r.map((w, k) => w - p[k]), m = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
      f.forEach((k) => m.forEach((w, j) => n[k][j] += w)); to.ix.push(...f.map((k) => first + k));
    }
  }
  n.forEach((m, k) => { const l = hypot(...m) || 1, u = m.map((v) => v / l), p = to.p[first + k]; to.n.push(u); to.uv.push([0, 0]); to.e.push([.12, 0]); to.c.push(paint(p, u).map((v) => v * (.88 + .24 * chance()))); });
}
const ball = (to, at, r, colour) => loft(to, [-1, -.8, -.35, .35, .8, 1].map((t) => { const w = r * Math.sqrt(max(0, 1 - t * t)); return [t * r, 0, w, w, w]; }), () => colour, 8, at);
/// A wing that is open: from the shoulder out to the side, thin, seen from both sides
function wing(to, long, wide, paint) {
  for (const side of [1, -1]) {
    const first = to.p.length, N = 8, M = 4;
    for (let i = 0; i <= N; i++) for (let k = 0; k <= M; k++) {
      const t = i / N, w = wide * (t < .45 ? 1 : 1 - .75 * ((t - .45) / .55) ** 1.6), back = k / M;
      to.p.push([t * long, .012 * sin(t * PI) * (1 - back) + .02 * sin(t * PI * .5) * 0, -.03 - .025 * sin(t * PI) + t * t * .06 + back * w]);
      to.n.push([0, side, 0]); to.uv.push([0, 0]); to.e.push([.12, 0]); to.c.push(paint(t, back, side).map((v) => v * (.88 + .24 * chance())));
    }
    for (let i = 0; i < N; i++) for (let k = 0; k < M; k++) { const a = first + i * (M + 1) + k, b = a + M + 1, f = [[a, a + 1, b], [b, a + 1, b + 1]]; for (const [p, q, r] of f) to.ix.push(...side > 0 ? [p, q, r] : [p, r, q]); }
  }
}

const WHITE = [.78, .76, .72], all = [];
function duck(name, coat, head, eye) {
  const back = [.055, .038, .028], body = heap('plain.' + name), h = heap(`plain.${name}.head`), w = heap(`plain.${name}.wing`);
  // the breast is round, the back flat, the tail short and lifted
  loft(body, [[-.165, .02, .002, .002, .002], [-.155, .02, .04, .035, .04], [-.12, .02, .068, .052, .06], [-.05, .018, .084, .062, .066], [.03, .018, .085, .064, .062], [.1, .022, .068, .052, .048], [.15, .035, .042, .03, .034], [.19, .05, .026, .008, .014], [.225, .062, .012, .003, .003]],
    ([x, y, z], n) => { const top = step(.035, .06, y + abs(x) * .12 - max(0, z) * .15), under = step(.09, .12, z) * (1 - step(.028, .045, y - (z - .12) * .28)); return mix(mix(mix(coat, back, top * step(-.12, -.06, z)), WHITE, under), back, step(.185, .2, z) * step(.045, .055, y)); });
  // the high forehead of its family, a long dark bill with a dark nail
  loft(h, [[-.108, .062, .001, .001, .001], [-.104, .062, .008, .003, .003], [-.085, .062, .0105, .005, .005], [-.068, .066, .009, .009, .006], [-.055, .072, .016, .018, .014], [-.03, .08, .025, .028, .025], [-.005, .078, .026, .029, .03], [.018, .068, .022, .026, .034], [.03, .045, .018, .02, .03]],
    ([, , z]) => z < -.0665 ? (z < -.1 ? [.02, .02, .022] : [.085, .095, .11]) : head);
  loft(h, [[-.02, .062, .02, .02, .02], [-.012, .03, .026, .03, .03], [.0, .0, .03, .03, .03], [.012, -.03, .034, .03, .03], [.02, -.05, .036, .02, .02]], () => head, 12);
  for (const s of [-1, 1]) { ball(h, [s * .0215, .087, -.034], .0052, eye); ball(h, [s * .0235, .087, -.0358], .0032, [.006, .006, .006]); }
  wing(w, .27, .1, (t, k, up) => k > .55 && t < .85 && up > 0 || up < 0 && t < .8 ? WHITE : back); // a broad white bar
  all.push(body, h, w);
}
duck('drake', [.155, .045, .018], [.135, .036, .016], [.75, .72, .62]); // chestnut, white under the tail, a white eye
duck('hen', [.095, .042, .022], [.085, .036, .02], [.05, .03, .02]);
{
  const slate = [.028, .029, .033], black = [.012, .012, .014], body = heap('plain.coot'), h = heap('plain.coot.head'), w = heap('plain.coot.wing');
  loft(body, [[-.15, .018, .002, .002, .002], [-.14, .02, .036, .035, .035], [-.1, .022, .066, .056, .056], [-.03, .024, .084, .07, .062], [.05, .024, .082, .07, .058], [.115, .02, .056, .05, .044], [.155, .014, .03, .024, .026], [.18, .008, .014, .006, .008]], () => slate);
  loft(h, [[-.078, .06, .001, .001, .001], [-.07, .061, .004, .005, .004], [-.055, .064, .0065, .011, .008], [-.042, .068, .011, .017, .012], [-.02, .076, .02, .022, .02], [0, .074, .022, .024, .026], [.016, .062, .019, .022, .03], [.026, .045, .016, .016, .026]],
    ([x, y, z]) => z < -.041 || z < -.026 && y > .078 && abs(x) < .011 ? [.80, .77, .70] : black); // the white bill goes up over the forehead
  loft(h, [[-.014, .06, .018, .018, .018], [-.006, .03, .022, .026, .026], [.004, 0, .028, .03, .03], [.014, -.03, .034, .03, .03], [.02, -.05, .036, .02, .02]], () => black, 12);
  for (const s of [-1, 1]) ball(h, [s * .0175, .082, -.022], .0038, [.25, .02, .012]);
  wing(w, .3, .11, (t, k) => k > .93 && t < .55 ? WHITE : slate); // a thin white edge
  all.push(body, h, w);
}
const {packed} = write(all, 'waterbirds');
console.log(all.map((q) => `${q.name} ${q.p.length}/${q.ix.length / 3}`).join(', '), (packed.length / 1e3).toFixed(0), 'KB packed');
