// The first lesson, shown inside the game: when the cat gets to its first gap time slows down and a paw shows what to do.
// Each move is shown until the player has made it once (gliding, which one can do without, twice at most), and never holds the game for long.
const {hypot, abs, min} = Math;
const SLOW = .22, HOLD = 2.6, AGAIN = 1.2; // speed of time, the longest it stays slow, the pause between two shows (seconds)
const WORDS = {
  swipe: {jump: 'נוגעים כדי לקפוץ', side: 'מחליקים לצד', glide: 'עוד נגיעה באוויר, ומרחפים'},
  keys: {jump: 'רווח כדי לקפוץ', side: 'חצים לצדדים', glide: 'עוד רווח באוויר, ומרחפים'},
  stickKeys: {jump: 'רווח כדי לקפוץ', side: 'חץ למעלה כדי לרוץ', glide: 'עוד רווח באוויר, ומרחפים'},
  tilt: {jump: 'הכפתור קופץ', side: 'מטים את הטלפון לצדדים', glide: 'עוד לחיצה באוויר, ומרחפים'},
  stick: {jump: 'הכפתור קופץ', side: 'דוחפים קדימה כדי לרוץ', glide: 'עוד לחיצה באוויר, ומרחפים'},
};

export const MOVES = ['jump', 'side', 'glide'];

export class Lesson {
  constructor(el, learned) { this.el = el; this.learned = learned; this.left = []; this.pace = 1; }
  start(how, moves = MOVES) { this.stop(); this.words = WORDS[how]; this.run = how.startsWith('stick'); this.lean = how === 'tilt'; this.left = [...moves]; this.shown = 0; this.wait = 0; }
  stop() { this.left = []; this.hide(); this.pace = 1; }
  of(how) { return WORDS[how]; }
  did(what) {
    if (!this.left.includes(what)) return;
    this.left = this.left.filter((k) => k !== what);
    if (this.now === what) { this.hide(); this.wait = AGAIN; }
    if (!this.left.length) this.learned();
  }
  // seconds that really passed; answers how fast time goes now. `held`: the cat stands and only a jump takes it on
  step(dt, sim, held) {
    this.wait -= dt;
    this.still = held ? (this.still || 0) + dt : 0;
    if (!this.left.length) { // the lesson is over: a reminder, only when the player seems not to know what to do
      if (this.now ? !held : this.still > 1.6) this.now ? this.hide() : this.show('jump');
      return this.pace = 1;
    }
    if (this.now) { if ((this.t += dt) > HOLD) { const {now} = this; this.hide(); this.wait = AGAIN; if (now === 'glide' && ++this.shown === 2) this.did(now); } }
    else if (this.left[0] === 'glide') { if (this.wait <= 0 && sim.st === 'air' && !sim.climbing && Math.abs(sim.v[1]) < 2) this.show('glide'); }
    else if (this.left.length && this.wait <= 0 && sim.st === 'ground') {
      if ((this.run || this.lean) && this.left.includes('side')) this.show('side');
      else if (this.left.includes('jump')) { if (held || gap(sim)) this.show('jump'); }
      else this.show('side');
    }
    return this.pace += ((this.now ? SLOW : 1) - this.pace) * min(1, dt * 14);
  }
  show(what) {
    this.now = what;
    this.t = 0;
    this.el.className = `on ${what}${this.run ? ' run' : this.lean ? ' lean' : ''}`; // `run`: the paw pushes ahead, not aside; `lean`: a phone that leans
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
