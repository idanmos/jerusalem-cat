// The first lesson: one short line at a time. It leaves as soon as the player does what it says, or by itself.
const STAY = 1800, GAP = 250, FIRST = 700;
const WORDS = {
  swipe: {side: 'מחליקים לצדדים', jump: 'מחליקים למעלה כדי לקפוץ'},
  keys: {side: 'חצים לצדדים', jump: 'רווח כדי לקפוץ'},
  stick: {side: 'גוררים כדי לרוץ', jump: 'הכפתור קופץ'},
};

export class Hints {
  constructor(el) { this.el = el; this.left = []; }
  // `how` is the way of playing: swipe, keys or stick
  start(how) { this.stop(); this.words = WORDS[how]; this.left = Object.keys(this.words); this.wait(FIRST); }
  stop() { clearTimeout(this.timer); this.left = []; this.now = null; this.el.classList.remove('on'); }
  did(what) {
    this.left = this.left.filter((k) => k !== what);
    if (this.now === what) this.next();
  }
  next() { this.now = null; this.el.classList.remove('on'); this.wait(GAP); }
  wait(ms) {
    clearTimeout(this.timer);
    this.timer = setTimeout(() => {
      this.now = this.left.shift();
      if (!this.now) return;
      this.el.textContent = this.words[this.now];
      this.el.classList.add('on');
      this.timer = setTimeout(() => this.next(), STAY);
    }, ms);
  }
}
