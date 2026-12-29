// A finger anywhere on the screen, as in the running games: a touch jumps, and short strokes go left, right, up and down.
// A stroke counts as soon as it is long enough, before the finger is lifted, and the same touch can go on to the next one.
const {abs, sign} = Math;
const FIRST = 16, AGAIN = 60; // pixels; a second stroke in the same direction has to be a clear one
const REST = 75; // ms; a finger that stays in place this long is no stroke, so the jump need not wait for it to lift

export class Swipe {
  // `on` answers side(-1 | 1), up(), down() and lift()
  constructor(pad, on) {
    this.on = on;
    this.id = null;
    pad.addEventListener('pointerdown', (e) => {
      if (this.id !== null) return;
      pad.setPointerCapture(this.id = e.pointerId);
      this.start(e);
      this.last = '';
      this.rest = setTimeout(() => this.touch(), REST);
    });
    pad.addEventListener('pointermove', (e) => { if (e.pointerId === this.id) this.move(e); });
    pad.addEventListener('pointerup', (e) => this.end(e, true));
    pad.addEventListener('pointercancel', (e) => this.end(e, false));
  }
  start(e) { this.x = e.clientX; this.y = e.clientY; }
  touch() { if (!this.last) { this.last = 'up'; this.on.up(); } }
  move(e) {
    const x = e.clientX - this.x, y = e.clientY - this.y, flat = abs(x) > abs(y), way = flat ? (x < 0 ? 'left' : 'right') : y < 0 ? 'up' : 'down';
    if (Math.max(abs(x), abs(y)) < (way === this.last ? AGAIN : FIRST)) return;
    this.last = way;
    this.start(e);
    if (flat) this.on.side(sign(x)); else this.on[way]();
  }
  end(e, lifted) {
    if (e.pointerId !== this.id) return;
    if (lifted) this.touch();
    this.drop();
  }
  // forget the finger: the phone may never tell that it was lifted
  drop() { this.id = null; clearTimeout(this.rest); this.on.lift(); }
}
