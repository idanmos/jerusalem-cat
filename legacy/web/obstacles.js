// What stands in the cat's way. A pattern says where the ways through are; a piece says what the thing is.
// Patterns come from a shuffled pack, so the way through is never a fixed left, right, left.
import * as T from './three.js';
import * as K from './kit.js';

const {round, max, min} = Math;
const STEEL = 0x9aa5aa, STONE = 0xe6d0a4, CAP = 0xf6e8c8;

// ---------- pieces: each fills a width with real things, and tells how high and deep it is ----------
// `put` works on the spot: put.model(name, x, y, z, yaw, scale), put.box(x, y, z, w, h, d, color, kind),
// put.stone(...the same, no kind), put.tube(x, y, z, radius, h, color), put.bar(from, to, radius, color), put.pot(x, y)
const row = (w, size) => { const n = max(1, round(w / size)); return Array.from({length: n}, (_, i) => (i + .5 - n / 2) * w / n); };
const PIECES = {
  coolers: {h: .95, d: .55, build(put, w) {
    put.box(0, 0, 0, w, .14, 1.1, 0x6f7a80, 'paint');
    for (const x of row(w, 1.15)) put.model('ac', x, .12, 0);
  }},
  heaters: {h: 1.45, d: .85, build(put, w) { for (const x of row(w, 1.45)) put.model('boiler', x, 0, 0); }},
  tanks: {h: 1.7, d: .6, build(put, w) { for (const x of row(w, 1.3)) put.model('tank', x, 0, 0, x * 3); }},
  crates: {h: 1.05, d: .45, build(put, w, r) {
    for (const x of row(w, .62)) for (let k = 0, n = 2 + (r() < .6); k < n; k++) put.model('crate', x, k * .36, 0, (r() - .5) * .3, 1.05);
  }},
  chairs: {h: .9, d: .5, build(put, w, r) { for (const x of row(w, .75)) put.model('chair', x, 0, 0, r() * 6, 1.05); }},
  vents: {h: 1.15, d: .4, build(put, w) { for (const x of row(w, 1.2)) { put.tube(x, 0, 0, .24, .7, STEEL); put.tube(x, .7, 0, .36, .36, 0xc3cbce); put.tube(x, 1.06, 0, .2, .08, STEEL); } }},
  barrier: {h: 1.05, d: .18, build(put, w) {
    for (const y of [.18, 1]) put.box(0, y, 0, w, .05, .05, 0xb9c0c2, 'paint');
    for (const x of row(w, .16)) put.box(x, .2, 0, .025, .82, .025, 0xb9c0c2, 'paint');
    for (const s of [-1, 1]) { put.box(s * (w / 2 - .03), .05, 0, .05, 1, .05, 0xb9c0c2, 'paint'); put.box(s * (w / 2 - .25), 0, 0, .05, .05, .6, 0x8a9295, 'paint'); }
  }},
  duct: {h: .5, d: .32, build(put, w) {
    put.box(0, .08, 0, w, .42, .56, STEEL, 'paint');
    for (const x of row(w, 1.1)) { put.box(x, .05, 0, .05, .48, .64, 0xc3cbce, 'paint'); put.box(x, 0, 0, .1, .1, .5, 0x4a5358, 'plain'); }
  }},
  planters: {h: .85, d: .55, build(put, w, r) {
    put.stone(0, 0, 0, w, .7, .9, STONE); put.stone(0, .7, 0, w + .12, .1, 1.02, CAP);
    for (const x of row(w, 1.5)) put.pot(x + (r() - .5) * .3, .78);
  }},
  bench: {h: .55, d: .4, build(put, w) {
    for (const x of row(w, 1.6)) put.stone(x, 0, 0, .3, .42, .6, STONE);
    for (const z of [-.22, 0, .22]) put.box(0, .42, z, w, .07, .17, 0x8a5a36, 'plain');
  }},
  step: {h: .5, d: .5, build(put, w) { put.stone(0, 0, 0, w, .4, .9, STONE); put.stone(0, .4, 0, w + .08, .1, 1, CAP); }},
};
Object.assign(PIECES, {
  boulders: {h: .95, d: .6, build(put, w, r) { for (const x of row(w, 1.05)) put.rock(x, .32, (r() - .5) * .2, .27 + r() * .06); }},
  bushes: {h: .9, d: .5, build(put, w, r) { for (const x of row(w, .85)) put.bush(x, 0, 0, 1 + r() * .25); }},
  trunk: {h: .52, d: .3, build(put, w) { put.trunk(0, .26, 0, w, .27); }},
  board: {h: 1.15, d: .2, build(put, w) {        // what lives here: a sign for visitors
    for (const s of [-1, 1]) put.box(s * (w / 2 - .12), 0, .05, .1, .95, .1, 0x8a6a48, 'wood');
    put.box(0, .55, 0, w, .6, .06, 0x4f6b3a, 'plain'); put.box(0, .6, .035, w - .12, .5, .02, 0xefe6cf, 'plain');
    for (const x of row(w - .3, .5)) put.box(x, .72, .05, .3, .26, .01, 0x7fa05a, 'plain');
  }},
});
Object.assign(PIECES, {           // on the roof of a train
  cooling: {h: .8, d: .8, build(put, w) {
    put.box(0, 0, 0, w, .7, 1.7, 0xd5dadc, 'paint'); put.box(0, .7, 0, w - .12, .06, 1.58, 0xc3cbce, 'paint');
    for (const z of [-.42, .42]) { put.tube(0, .72, z, min(.34, w * .36), .07, 0x39434a); put.tube(0, .78, z, .1, .03, STEEL); }
    for (let i = 0; i < 5; i++) put.box(0, .14 + i * .1, .86, w - .3, .04, .02, 0x59646b, 'plain');
  }},
  cooler: {h: .45, d: .45, build(put, w) { put.box(0, 0, 0, w, .4, .9, 0xd5dadc, 'paint'); put.box(0, .4, 0, w - .14, .04, .78, 0x39434a, 'plain'); }},
  pantograph: {h: 1.2, d: .55, build(put, w) {
    put.box(0, 0, 0, w, .12, 1.1, 0x39434a, 'paint');
    for (const s of [-1, 1]) for (const z of [-.42, .42]) put.tube(s * (w / 2 - .14), .12, z, .06, .16, 0x8a3b2a);
    for (const s of [-1, 1]) { // two arms with an elbow, and the bow that touches the wire
      const x = s * (w / 2 - .16);
      put.bar([x, .24, -.35], [x * .8, .72, .45], .035, 0xb33a32); put.bar([x * .8, .72, .45], [x * .6, 1.14, -.3], .026, 0xb33a32);
    }
    put.bar([-w * .4, .72, .45], [w * .4, .72, .45], .03, 0xb33a32);
    for (const z of [-.42, -.18]) put.bar([-w / 2, 1.14, z], [w / 2, 1.14, z], .028, 0x59646b);
  }},
});
Object.assign(PIECES, {           // on the plastered roofs of the Old City
  shafts: {h: 1.1, d: .6, build(put, w) { // light for the market below: a stone box with slits and a slab
    for (const x of row(w, 1.5)) {
      put.box(x, 0, 0, 1.2, .95, 1.1, 0xeadfc8, 'plaster'); put.box(x, .95, 0, 1.42, .14, 1.32, 0xf6efe0, 'plaster');
      for (const z of [-.56, .56]) for (const i of [-1, 0, 1]) put.box(x + i * .32, .4, z, .16, .4, .02, 0x2a2620, 'plain');
    }
  }},
  cupolas: {h: 1.05, d: .7, build(put, w) { for (const x of row(w, 1.6)) { put.tube(x, 0, 0, .76, .3, 0xe2d6bd, 'plaster'); put.dome(x, .3, 0, .72, 0xf3ecdc); } }},
  vault: {h: .5, d: .55, build(put, w) { put.vault(0, 0, 0, w, .56, .9, 0xefe6d3); }},
});
Object.assign(PIECES, {           // on the lawns of the park
  tables: {h: .8, d: .62, build(put, w) {
    for (const z of [-.24, 0, .24]) put.box(0, .72, z, w, .06, .22, 0xc79a63, 'wood');
    for (const s of [-1, 1]) put.box(0, .42, s * .62, w, .05, .24, 0xbb8d58, 'wood');
    for (const x of row(w, 1.5)) { put.box(x, 0, 0, .08, .72, .5, 0x5e676b, 'paint'); put.box(x, .34, 0, .08, .07, 1.3, 0x5e676b, 'paint'); }
  }},
  grills: {h: .95, d: .4, build(put, w) {    // the grill that every picnic brings
    for (const x of row(w, 1.15)) {
      for (const s of [-1, 1]) for (const z of [-.18, .18]) put.box(x + s * .38, 0, z, .03, .74, .03, 0x3c4246, 'paint');
      put.box(x, .72, 0, .9, .16, .46, 0x2a2d30, 'paint'); put.box(x, .88, 0, .8, .03, .38, 0x6a3a26, 'plain');
      for (let i = -4; i <= 4; i++) put.box(x + i * .09, .92, 0, .012, .012, .44, 0xaab2b5, 'paint');
    }
  }},
  hedge: {h: .9, d: .5, build(put, w, r) { for (const x of row(w, .6)) put.bush(x, 0, 0, .95 + r() * .12); }},
  beam: {h: .5, d: .22, build(put, w) {      // a balance beam of the playground
    put.box(0, .36, 0, w, .14, .26, 0xf2b632, 'paint'); for (const x of row(w, 1.6)) put.box(x, 0, 0, .12, .36, .18, 0x2f7fc1, 'paint');
  }},
});
const PLACES = {
  lawn: {high: ['tables', 'hedge', 'grills', 'boulders', 'tables', 'chairs'], low: ['beam', 'bench', 'trunk']},
  garden: {high: ['planters', 'chairs', 'heaters', 'planters', 'coolers'], low: ['bench', 'step']},
  campus: {high: ['planters', 'vents', 'chairs', 'planters', 'coolers'], low: ['bench', 'step']},
  souk: {high: ['shafts', 'cupolas', 'tanks', 'vents', 'shafts', 'crates'], low: ['vault', 'step', 'vault', 'duct']},
  mishkenot: {high: ['planters', 'chairs', 'heaters', 'planters'], low: ['bench', 'step']},
  terrace: {high: ['boulders', 'bushes'], low: ['trunk', 'bench']},
  deck: {high: ['board', 'crates'], low: ['bench', 'trunk']},
  hall: {high: ['coolers', 'vents', 'coolers', 'crates'], low: ['duct']},
  roof: {high: ['heaters', 'coolers', 'tanks', 'chairs', 'vents', 'crates'], low: ['duct', 'bench']},
  car: {high: ['cooling', 'pantograph'], low: ['duct', 'cooler'], pack: ['side', 'hurdle', 'side', 'half']},
  wall: {high: ['planters', 'barrier'], low: ['step', 'bench']},
};

// ---------- patterns: parts are [middle, width] in shares of the roof, `way` is where to run ----------
const PATTERNS = {
  side: (s) => ({high: [[s * .24, .5]], way: -s * .27}),
  gate: () => ({high: [[-.35, .28], [.35, .28]], way: 0}),
  island: (s) => ({high: [[0, .34]], way: s * .33}),
  hurdle: () => ({low: [[0, .94]], way: 0, leap: true}),
  half: (s) => ({high: [[s * .33, .32]], low: [[-s * .17, .62]], way: -s * .2, leap: true}),
};
const PACK = ['side', 'hurdle', 'gate', 'side', 'island', 'half'];

export class Obstacles {
  constructor(builder) { this.b = builder; }
  // the next card that differs from the one before it
  draw(name, cards) {
    const pack = this[name] ||= {};
    if (!pack.left?.length) { pack.left = cards.map((c) => [this.b.r(), c]).sort((a, b) => a[0] - b[0]).map((c) => c[1]); }
    let i = pack.left.findIndex((c) => c !== pack.last);
    if (i < 0) i = 0;
    return pack.last = pack.left.splice(i, 1)[0];
  }
  // one obstacle across roof `p`, `z` along it. `free` is a side that must stay clear of high things.
  // Returns the point to run through and the fruit that shows the way
  place(p, kind, w, z, free = 0) {
    const {b} = this, {r} = b, name = free ? this.draw('beside', ['side', 'half']) : this.draw(PLACES[kind].pack ? kind : 'patterns', PLACES[kind].pack || PACK);
    const side = free ? -free : r() < .5 ? -1 : 1, plan = PATTERNS[name](side), place = PLACES[kind];
    for (const [x, share] of plan.high || []) this.build(p, this.draw(kind + 'high', place.high), x * w, z, share * w);
    for (const [x, share] of plan.low || []) this.build(p, this.draw(kind + 'low', place.low), x * w, z, share * w);
    const x = plan.way * w, fruit = [-1, 0, 1].map((i) => [x, plan.leap ? (i ? 1.15 : 1.9) : .8, z + i * 1.5]);
    return {x, fruit, side: name === 'side' || name === 'half' ? side : 0};
  }
  build(p, piece, x, z, w) {
    const {b} = this, bins = b.bin(), {h, d, build} = PIECES[piece], at = (lx, lz) => b.at(x + lx, z + lz, p);
    build({
      model: (n, lx, y, lz, yaw = 0, s = 1) => { const [a, c] = at(lx, lz); bins.model(n, a, p.y + y, c, p.yaw + yaw, s); },
      box: (lx, y, lz, sx, sy, sz, color, kind) => { const [a, c] = at(lx, lz); bins.geo(new T.BoxGeometry(sx, sy, sz), new T.Matrix4().makeRotationY(p.yaw).setPosition(a, p.y + y + sy / 2, c), color, kind); },
      tube: (lx, y, lz, radius, tall, color, kind = 'paint') => { const [a, c] = at(lx, lz); bins.geo(new T.CylinderGeometry(radius, radius, tall, 18), new T.Matrix4().makeTranslation(a, p.y + y + tall / 2, c), color, kind); },
      dome: (lx, y, lz, radius, color) => { const [a, c] = at(lx, lz); bins.geo(new T.SphereGeometry(radius, 20, 9, 0, 2 * Math.PI, 0, Math.PI / 2), new T.Matrix4().makeTranslation(a, p.y + y, c), color, 'plaster'); },
      vault: (lx, y, lz, long, depth, flat, color) => { const [a, c] = at(lx, lz); bins.geo(new T.CylinderGeometry(depth, depth, long, 20, 1, false, 0, Math.PI), new T.Matrix4().makeRotationY(p.yaw).multiply(new T.Matrix4().makeRotationZ(Math.PI / 2)).multiply(new T.Matrix4().makeScale(flat, 1, 1)).setPosition(a, p.y + y, c), color, 'plaster'); },
      bar: (from, to, radius, color) => { const [u, v] = [from, to].map(([lx, y, lz]) => { const [a, c] = at(lx, lz); return new T.Vector3(a, p.y + y, c); }); bins.geo(new T.TubeGeometry(new T.LineCurve3(u, v), 1, radius, 8), new T.Matrix4(), color, 'paint'); },
      stone: (lx, y, lz, sx, sy, sz, color) => { const [a, c] = at(lx, lz); bins.add(K.collect(() => K.box(0, 0, 0, sx, sy, sz, color, 3)), a, p.y + y, c, p.yaw); },
      rock: (lx, y, lz, s) => { const [a, c] = at(lx, lz); bins.scan('r0', a, p.y + y, c, a * 3, s, 0xe2d3b0, 0, .9); },
      bush: (lx, y, lz, s) => { const [a, c] = at(lx, lz); b.bush(a, p.y + y, c, s); },
      trunk: (lx, y, lz, long, radius) => { const [a, c] = at(lx, lz); bins.geo(new T.CylinderGeometry(radius * .92, radius, long, 14), new T.Matrix4().makeRotationY(p.yaw).multiply(new T.Matrix4().makeRotationZ(Math.PI / 2)).setPosition(a, p.y + y, c), 0x8f8274, 'bark'); },
      pot: (lx, y) => { const [a, c] = at(lx, 0); b.planter(a, c, p.y + y); },
    }, w, b.r);
    const [a, c] = at(0, 0);
    b.plat({kind: 'crate', x: a, z: c, y: p.y + h, hx: w / 2, hz: d, b: p.y});
  }
}
