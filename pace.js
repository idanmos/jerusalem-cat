// Keeps the game smooth on every phone: when frames come late it gives up detail one step at a time, and takes a step
// back when there is time to spare. The level it settles on is remembered for the next visit.
const LATE = .0225, HELD = .031, SLOW = .037, EASY = .0176;
const {min, max} = Math;
const EVEN = 1 / 30, SPARE = 1 / 75, TRY = 30; // the steady beat of a phone that can't do more, and how long until it is let off once
const LOOK = .8, CALM = 12; // seconds before a step down, and before trying a step up
export const LAST = 5;

// where to begin: phones with a small graphics chip start light and need no stutter to find it out
export function firstLevel(chip, cores, touch) {
  if (!touch) return 0;
  if (/Mali-(T|G3|G5[12]|G68 MC[1-3]\b)|Adreno.*? [2-5]\d\d\b|Adreno.*? 6[01]\d\b|PowerVR/i.test(chip)) return LAST;
  if (/Mali-(G57|G7[126])\b|Adreno.*? 6[1-4]\d\b/i.test(chip)) return 3;
  return cores <= 4 ? 1 : 0;
}

export class Pace {
  constructor(level, change) { this.level = level; this.change = change; this.lock = false; this.all = this.slow = 0; this.gap = 0; this.start(); }
  start() { this.mean = .016; this.time = this.frames = 0; this.steps = 0; }
  get fps() { return 1 / this.mean; }
  // the shortest time between two pictures. A light level draws every other picture of a screen that shows 120 a second: more would
  // only heat the phone. And when even the lightest level is late, every picture takes the same time: an even 30 looks smoother than a jumping 45
  get least() { return this.gap || (this.level > 1 ? SPARE : 0); }
  // `dt` is the true time between two frames, in seconds
  frame(dt) {
    if (dt > .5) return; // the page was away
    this.time += dt;
    this.all++;
    if (dt > .05) this.slow++;
    this.mean += (dt - this.mean) * min(.12, max(.03, dt * 2));
    if (this.gap) {
      if (this.time > TRY && !this.tried) { this.tried = true; this.gap = 0; this.go(this.level); }
      return;
    }
    if (this.lock || this.time < LOOK || ++this.frames < 12) return;
    if (this.mean > LATE) this.down();
    else if (this.mean < EASY && this.time > CALM && this.level > 0) this.up();
  }
  down() {
    if (!this.steps) { this.from = this.level; this.first = this.mean; }
    // an even 30 a second that two steps did not change: the phone itself holds the frames back, as in low power mode, so detail is not to blame.
    // A phone that is slower than that is simply busy, and goes on down
    else if (this.steps > 1 && this.first > HELD && this.first < SLOW && this.mean > this.first * .92) { this.lock = true; return this.go(this.from); }
    if (this.level === LAST) { this.gap = EVEN; this.time = 0; return; }
    if (this.rose) this.lock = true;
    this.steps++;
    this.go(min(LAST, this.level + (this.mean > SLOW ? 2 : 1)));
  }
  up() { this.rose = true; this.steps = 0; this.go(this.level - 1); }
  go(level) { this.level = level; this.time = this.frames = 0; this.mean = .016; this.change(level); }
}
