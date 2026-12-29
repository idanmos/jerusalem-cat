// Short strokes of a finger, as in the running games: left, right, up, down. A stroke counts as soon as it is long
// enough, before the finger is lifted, and the same touch can go on to the next one.
const {abs, sign} = Math;
const FIRST = 24, AGAIN = 60; // pixels; a second stroke in the same direction has to be a clear one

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
    });
    pad.addEventListener('pointermove', (e) => { if (e.pointerId === this.id) this.move(e); });
    for (const t of ['pointerup', 'pointercancel']) pad.addEventListener(t, (e) => { if (e.pointerId === this.id) { this.id = null; on.lift(); } });
  }
  start(e) { this.x = e.clientX; this.y = e.clientY; }
  move(e) {
    const x = e.clientX - this.x, y = e.clientY - this.y, flat = abs(x) > abs(y), way = flat ? (x < 0 ? 'left' : 'right') : y < 0 ? 'up' : 'down';
    if (Math.max(abs(x), abs(y)) < (way === this.last ? AGAIN : FIRST)) return;
    this.last = way;
    this.start(e);
    if (flat) this.on.side(sign(x)); else this.on[way]();
  }
}
