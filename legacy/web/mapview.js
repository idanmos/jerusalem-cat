// Looking around the stage map: one finger moves it, two fingers bring it closer or farther, and so does a mouse wheel.
import {clamp} from './world.js';

const {hypot, tan, exp} = Math;
const NEAR = .32, FAR = 2.6, TAP = 9;   // how close and how far; a finger that moves less than this many pixels only taps

export class MapView {
  // `on()` tells whether the map is open, `place()` gives the chosen stage as [x, z], `half` is how far one may go
  constructor(cam, on, place, half) {
    Object.assign(this, {cam, on, place, half, zoom: 1, x: 0, z: 0, fingers: new Map(), moved: 0, pitch: .8, far: 9});
    addEventListener('pointerdown', (e) => {
      if (!on() || !(e.target.id === 'map' || e.target.closest?.('canvas,#pins'))) return;
      if (!this.fingers.size) this.moved = 0;
      this.fingers.set(e.pointerId, [e.clientX, e.clientY]);
    }, true);
    addEventListener('pointermove', (e) => { if (on() && this.fingers.has(e.pointerId)) this.move(e); }, true);
    for (const t of ['pointerup', 'pointercancel']) addEventListener(t, (e) => this.fingers.delete(e.pointerId), true);
    // a drag that ends on a stage does not choose it
    addEventListener('click', (e) => { if (on() && this.moved > TAP && e.detail && e.target.closest('#pins')) { e.stopPropagation(); e.preventDefault(); } }, true);
    addEventListener('wheel', (e) => { if (on() && !e.target.closest('.scroll')) this.scale(exp(clamp(e.deltaY, -60, 60) * .004), e.clientX, e.clientY); }, {passive: true});
  }
  get held() { return this.fingers.size > 0; }
  // the middle of the fingers, and how far apart they are
  grip() {
    const all = [...this.fingers.values()].slice(0, 2), [a, b = a] = all;
    return {x: (a[0] + b[0]) / 2, y: (a[1] + b[1]) / 2, wide: hypot(a[0] - b[0], a[1] - b[1])};
  }
  move(e) {
    const was = this.grip();
    this.fingers.set(e.pointerId, [e.clientX, e.clientY]);
    const now = this.grip();
    this.moved += hypot(now.x - was.x, now.y - was.y) + Math.abs(now.wide - was.wide);
    if (this.moved < TAP && this.fingers.size < 2) return;
    this.pan(was.x - now.x, was.y - now.y);
    if (was.wide > 12 && now.wide > 12) this.scale(was.wide / now.wide, now.x, now.y);
  }
  // metres of the model under one pixel
  get pixel() { return 2 * this.far * this.zoom * tan(this.cam.fov * Math.PI / 360) / innerHeight; }
  pan(dx, dy) { this.go(this.x + dx * this.pixel, this.z + dy * this.pixel / this.pitch); }
  // the point under the fingers stays under them
  scale(k, px, py) {
    const to = clamp(this.zoom * k, NEAR, FAR), rest = 1 - to / this.zoom;
    this.pan((px - innerWidth / 2) * rest, (py - innerHeight / 2) * rest);
    this.zoom = to;
  }
  go(x, z) {
    const [a, b] = this.place(), [w, h] = this.half;
    this.x = clamp(a + x, -w, w) - a;
    this.z = clamp(b + z, -h, h) - b;
  }
  center() { this.x = this.z = 0; }
}
