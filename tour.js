// The order of a visit to the city, place by place. Numbers are places in LEVELS: they name the map files and the saved
// games, so a place keeps its number for good, and only this order changes.
const ORDER = [4, 0, 1, 9, 2, 7, 5, 8, 3, 10, 6, 11, 12];

export class Tour {
  // `done()` gives the saved results by number
  constructor(levels, done) {
    this.order = ORDER.filter((i) => levels[i]);
    this.ready = this.order.filter((i) => !levels[i].soon);
    this.runs = this.ready.filter((i) => !levels[i].roam); // the places with a way to run and an end
    this.done = done;
  }
  // every place that is built may be chosen at any time; the order is only the recommended way
  open(i) { return this.ready.includes(i); }
  waiting() { return this.runs.find((i) => !this.done()[i]) ?? this.runs[0]; }
  after(i) { return this.runs[this.runs.indexOf(i) + 1]; }
  number(i) { return this.order.indexOf(i) + 1; }
  beside(i, d) { return this.order[Math.min(this.order.length - 1, Math.max(0, this.order.indexOf(i) + d))]; }
}
