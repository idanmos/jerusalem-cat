// The hero's cape: in a glide the kerchief unrolls into a long cape. It is tied at the neck, lies over the shoulders and
// the back, and streams out behind the tail. It hangs on the chest bone, so it turns, leans and breathes with the cat.
import * as T from './three.js';

const {sin, min, max} = Math, lerp = (a, b, t) => a + (b - a) * t;
const ACROSS = 14, ALONG = 22;
const NECK = -1.42, LONG = 5.3; // from the neck back, in the units of the cat's body (one is 35 cm)
// the line of the back that the cape lies on, fur included, from the chest joint: how far back, how high
const BACK = [[-1.42, 1.02], [-1, .83], [-.4, .66], [.2, .56], [1, .62], [1.6, .66], [2.6, .72], [4, .62]];
const back = (z) => { let i = 1; while (i < BACK.length - 1 && BACK[i][0] < z) i++; const [a, b] = [BACK[i - 1], BACK[i]]; return lerp(a[1], b[1], min(1, max(0, (z - a[0]) / (b[0] - a[0])))); };

export class Cape {
  constructor(cat, material) {
    this.cat = cat;
    this.open = 0;
    this.mesh = new T.Mesh(new T.PlaneGeometry(1, 1, ACROSS, ALONG), material);
    this.mesh.castShadow = true;
    this.mesh.frustumCulled = false;
    cat.B.chest.add(this.mesh);
  }

  step(dt, t, gliding) {
    const open = this.open = lerp(this.open, gliding ? 1 : 0, min(1, dt * (gliding ? 5 : 8)));
    this.cat.B.cape.scale.setScalar(max(.01, 1 - open * 1.6)); // the loose end of the kerchief becomes the cape
    this.mesh.visible = open > .04;
    if (!this.mesh.visible) return;
    const p = this.mesh.geometry.attributes.position;
    for (let j = 0; j <= ALONG; j++) {
      const v = j / ALONG, z = NECK + LONG * v * open, free = max(0, v - .4) / .6; // past the hips it is free in the wind
      const wide = lerp(.42, 1.3, 1 - (1 - v) ** 1.7) * lerp(.6, 1, open), drop = lerp(.5, .3, v);
      for (let i = 0; i <= ACROSS; i++) {
        const u = i / ACROSS * 2 - 1;
        const wave = free * (.17 * sin(t * 5 - v * 7 + u * .7) + .05 * sin(t * 9 - v * 12 - u * 2)) + .02 * sin(t * 7 - v * 9) * v;
        p.setXYZ(j * (ACROSS + 1) + i, u * wide + free * .1 * sin(t * 3 - v * 4), back(z) - u * u * drop + wave, z + .6);
      }
    }
    p.needsUpdate = true;
    this.mesh.geometry.computeVertexNormals();
  }
}
