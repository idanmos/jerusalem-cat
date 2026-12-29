// The first lesson, shown inside the game: when the cat gets to its first gap time slows down and a paw shows what to do.
// Each move is shown until the player has made it once, and never holds the game for long.
const {hypot, abs, min} = Math;
const SLOW = .22, HOLD = 2.6, AGAIN = 1.2; // speed of time, the longest it stays slow, the pause between two shows (seconds)
const WORDS = {
  swipe: {jump: 'נוגעים כדי לקפוץ', side: 'מחליקים לצד'},
  keys: {jump: 'רווח כדי לקפוץ', side: 'חצים לצדדים'},
  stick: {jump: 'הכפתור קופץ', side: 'גוררים כדי לרוץ'},
};

export class Lesson {
  constructor(el, learned) { this.el = el; this.learned = learned; this.left = []; this.pace = 1; }
  start(how) { this.stop(); this.words = WORDS[how]; this.left = ['jump', 'side']; this.wait = 0; }
  stop() { this.left = []; this.hide(); this.pace = 1; }
  did(what) {
    if (!this.left.includes(what)) return;
    this.left = this.left.filter((k) => k !== what);
    if (this.now === what) { this.hide(); this.wait = AGAIN; }
    if (!this.left.length) this.learned();
  }
  // seconds that really passed; answers how fast time goes now
  step(dt, sim) {
    this.wait -= dt;
    if (this.now) { if ((this.t += dt) > HOLD) { this.hide(); this.wait = AGAIN; } }
    else if (this.left.length && this.wait <= 0 && sim.st === 'ground') {
      if (this.left.includes('jump')) { if (gap(sim)) this.show('jump'); }
      else this.show('side');
    }
    return this.pace += ((this.now ? SLOW : 1) - this.pace) * min(1, dt * 14);
  }
  show(what) {
    this.now = what;
    this.t = 0;
    this.el.className = 'on ' + what;
    this.el.lastElementChild.textContent = this.words[what];
  }
  hide() { this.now = null; this.el.className = ''; }
}

// is the roof about to end under the running cat?
function gap(sim) {
  const l = hypot(sim.v[0], sim.v[2]);
  if (l < 4) return false;
  const x = sim.p[0] + sim.v[0] / l * 2.2, z = sim.p[2] + sim.v[2] / l * 2.2;
  return !sim.L.plats.some((q) => {
    const a = (x - q.x) * q.c - (z - q.z) * q.s, b = (x - q.x) * q.s + (z - q.z) * q.c;
    return abs(a) < q.hx && abs(b) < q.hz && abs(q.y + (q.slope || 0) * b - sim.p[1]) < .7;
  });
}
