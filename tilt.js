// Steering by tilting the phone: how far it leans to the side, whatever way it is held.
const {sin, cos, asin, abs, sign, min, max, exp, PI} = Math, RAD = PI / 180;
const DEAD = 2.5, MOST = 20; // degrees: a lean this small is none, and this much is all the way aside

// the lean of the screen to the right, in degrees. `turned` is how the picture stands on the phone: 0, 90, 180 or 270
export function lean(beta, gamma, turned = 0) {
  const b = beta * RAD, g = gamma * RAD, t = turned * RAD;
  const x = -cos(b) * sin(g), y = sin(b); // the way up, as the phone feels it
  return -asin(max(-1, min(1, x * cos(t) - y * sin(t)))) / RAD;
}

export class Tilt {
  constructor() { this.on = false; this.side = 0; this.middle = null; this.hear = (e) => this.read(e); }
  // must be called from a tap: an iPhone asks the player. Answers whether the phone can do it
  async start() {
    const D = window.DeviceOrientationEvent;
    if (!D) return false;
    try { if (D.requestPermission && await D.requestPermission() !== 'granted') return false; } catch { return false; }
    if (!this.on) { this.on = true; this.now = null; addEventListener('deviceorientation', this.hear); }
    this.center();
    for (let i = 0; i < 12 && this.now === null; i++) await new Promise((r) => setTimeout(r, 100));
    if (this.now === null) this.stop();
    return this.on;
  }
  stop() { this.on = false; this.side = 0; removeEventListener('deviceorientation', this.hear); }
  // the way the phone is held now is straight ahead
  center() { this.middle = null; this.side = 0; }
  read({beta, gamma}) {
    if (beta === null || gamma === null) return;
    const turned = ((window.orientation ?? screen.orientation?.angle ?? 0) + 360) % 360;
    if (turned !== this.turned) { this.turned = turned; this.center(); }
    this.now = lean(beta, gamma, turned);
  }
  // how far aside the cat should run, from -1 to 1
  step(dt) {
    if (this.now === null) return 0;
    this.middle ??= this.now;
    const d = this.now - this.middle, to = sign(d) * min(1, max(0, abs(d) - DEAD) / (MOST - DEAD));
    return this.side += (to - this.side) * (1 - exp(-dt * 9));
  }
}
