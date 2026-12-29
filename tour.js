// The order of a visit to the city, place by place. Numbers are places in LEVELS: they name the map files and the saved
// games, so a place keeps its number for good, and only this order changes.
const ORDER = [4, 0, 1, 9, 2, 7, 5, 8, 3, 10, 6];

export class Tour {
  // `done()` gives the saved results by number
  constructor(levels, done) {
    this.order = ORDER.filter((i) => levels[i]);
    this.ready = this.order.filter((i) => !levels[i].soon);
    this.done = done;
  }
  // a place opens after the one before it; what was already visited stays open
  open(i) {
    const k = this.ready.indexOf(i), done = this.done();
    return k === 0 || k > 0 && !!(done[i] || done[this.ready[k - 1]]);
  }
  waiting() { return this.ready.find((i) => !this.done()[i]) ?? this.ready[0]; }
  after(i) { return this.ready[this.ready.indexOf(i) + 1]; }
  number(i) { return this.order.indexOf(i) + 1; }
  beside(i, d) { return this.order[Math.min(this.order.length - 1, Math.max(0, this.order.indexOf(i) + d))]; }
}
