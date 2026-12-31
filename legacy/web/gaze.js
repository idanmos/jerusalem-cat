// What catches the cat's eye: the next pomegranate, a kitten, a pigeon, somebody passing by. It looks for a moment, then ahead again.
const {hypot, atan2, PI, random} = Math;
const FAR = 9, SIDE = 1.9; // metres, and how far to the side a head can turn

export class Gaze {
  constructor() { this.rest = 1; this.at = null; }
  // `things` is a list of {p: [x, y, z], pull}: the stronger the pull and the closer it is, the better the chance
  look(dt, from, face, things) {
    const see = ([x, y, z]) => {
      const dx = x - from[0], dz = z - from[2], far = hypot(dx, dz);
      return {far, side: (atan2(-dx, -dz) - face + PI * 5) % (2 * PI) - PI, up: atan2(y - from[1] - .4, far)};
    };
    if ((this.rest -= dt) < 0) {
      this.at = null;
      let best = 0;
      if (this.had) this.had = false; // ahead, before the next thing
      else for (const o of things()) {
        const s = see(o.p), value = o.pull / (1 + s.far) * (.4 + random());
        if (s.far > .5 && s.far < FAR && Math.abs(s.side) < SIDE && value > best) { best = value; this.at = o; }
      }
      this.had = !!this.at;
      this.rest = this.at ? .7 + random() * 1.1 : .4 + random() * .9;
    }
    if (!this.at) return null;
    const s = see(this.at.p);
    if (s.far > FAR || Math.abs(s.side) > SIDE + .3) { this.rest = 0; return null; }
    return {side: s.side, up: s.up, glad: !!this.at.glad};
  }
}
