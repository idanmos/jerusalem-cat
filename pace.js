// Keeps the game smooth on every phone: when frames come late it gives up detail one step at a time, and takes a step
// back when there is time to spare. The level it settles on is remembered for the next visit.
const LATE = .0225, EASY = .0176, LAST = 4;
const LOOK = 50, CALM = 720; // frames before a step down, and before trying a step up

export class Pace {
  constructor(level, change) { this.level = level; this.change = change; this.lock = false; this.start(); }
  start() { this.mean = .016; this.frames = 0; this.steps = 0; }
  // `dt` is the time between two frames, in seconds
  frame(dt) {
    if (this.lock) return;
    this.frames++;
    this.mean += (dt - this.mean) * .03;
    if (this.frames < LOOK) return;
    if (this.mean > LATE) this.down();
    else if (this.mean < EASY && this.frames > CALM && this.level > 0) this.up();
  }
  down() {
    if (!this.steps) { this.from = this.level; this.first = this.mean; }
    // two steps that changed nothing: the phone itself holds the frames back, as in low power mode, so detail is not to blame
    else if (this.steps > 1 && this.mean > this.first * .92) { this.lock = true; return this.go(this.from); }
    if (this.level === LAST) return;
    if (this.rose) this.lock = true;
    this.steps++;
    this.go(this.level + 1);
  }
  up() { this.rose = true; this.steps = 0; this.go(this.level - 1); }
  go(level) { this.level = level; this.frames = 0; this.mean = .016; this.change(level); }
}
