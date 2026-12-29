// The dogs of the park: they sniff about, run to see who is there, trot beside the cat and wag their tails.
import {puppets} from './puppets.js';
import {quadruped} from './quadruped.js';
import {lerp} from './world.js';
import {Walker} from './npc.js';

const {sin, cos, PI, abs, hypot, min, max} = Math;
const JOINTS = {neck: [.41, -.2], nape: [.585, -.29], hips: [[.41, -.19], [.41, .22]], knees: [[.235, -.19], [.225, .245]], tail: [.45, .28]};

// aLook: x head down 0..1, y turn of the head, z how glad it is (the tail), w which coat
const LIMBS = quadruped(JOINTS, 'spinY(v-vec3(0.,.45,.28)*place,sin(uTime*17.+ph)*.55*aLook.z)+vec3(0.,.45,.28)*place') + `
bool worn(){ return true; }
vec3 paint(vec3 p){
  float k=aTag.y, w=aLook.w;
  if(k>4.5) return vec3(.55,.05,.04);
  if(k>3.5) return vec3(.03,.025,.022);
  vec3 coat=w<.3?vec3(.62,.42,.22):w<.55?vec3(.80,.70,.54):w<.8?vec3(.07,.055,.05):vec3(.36,.18,.08), pale=w<.55?vec3(.86,.78,.66):vec3(.82,.77,.70);
  float under=aTag.x<.5?smoothstep(.36,.32,p.y):aTag.x<1.5?smoothstep(-.27,-.31,p.z):aTag.x>10.5?smoothstep(.6,.63,p.y):0.;
  if(k>.5&&k<1.5) under=max(smoothstep(-.37,-.41,p.z),smoothstep(.57,.55,p.y));
  if(k>2.5) under=smoothstep(.16,.09,p.y);
  if(k>1.5&&k<2.5) return coat*.75;
  return mix(coat,pale,under);
}`;

export let Pack;
export async function loadDogs() {
  Pack = await puppets({name: 'dogs', most: 12, models: ['dog'], paints: ['coat', 'face', 'ear', 'leg', 'dark', 'collar'], limbs: LIMBS, each: {aGait: 4, aLook: 4}});
}

export class Dog extends Walker {
  static first = 'sniff';
  constructor(pack, place, floor, r) {
    super(pack.join({aGait: [r() * 6, 0, 0, 0], aLook: [0, 0, .3, r()]}), {...place, range: 85}, floor);
    Object.assign(this, {r, home: [place.x, place.z], down: 1, glad: .2, side: 0, patience: 2 + r() * 4, tired: 0});
    this.body.g.scale.setScalar(1.5 + r() * .3);
  }
  sees({hero}) { return this.near < 15 && this.tired <= 0 && abs(hero.p[1] - this.pos.y) < 6; }
  mood(down, glad, dt) { this.down = lerp(this.down, down, min(1, dt * 5)); this.glad = lerp(this.glad, glad, min(1, dt * 3)); }
  sniff(world, dt) {
    this.still(dt);
    this.mood(1, .25, dt);
    if (this.sees(world)) { world.emit('bark', this); return this.enter('greet'); }
    if (this.clock > this.patience) {
      const a = this.r() * 2 * PI, d = 3 + this.r() * 7;
      this.goal = [this.home[0] + sin(a) * d, this.home[1] + cos(a) * d];
      this.enter('trot');
    }
  }
  trot(world, dt) {
    this.mood(.1, .5, dt);
    if (this.sees(world)) return this.enter('greet');
    if (!this.walk(...this.goal, 2.4, dt) || this.clock > 8) { this.patience = 2 + this.r() * 5; this.enter('sniff'); }
  }
  // along with the hero, on its own grass, a little to the side
  greet(world, dt) {
    const {p, v} = world.hero;
    this.mood(0, 1, dt);
    if (this.near > 20 || this.clock > 9) { this.tired = 10; return this.enter('back'); }
    const k = 3 / max(this.near, .1), x = p[0] + v[0] * .5 + (this.pos.x - p[0]) * k, z = p[2] + v[2] * .5 + (this.pos.z - p[2]) * k;
    if (this.near < 3.2 && hypot(v[0], v[2]) < 1 || !this.walk(x, z, 7.4, dt)) { this.still(dt); this.turn(p, dt); }
  }
  back(world, dt) {
    this.mood(.2, .5, dt);
    if (!this.walk(...this.home, 2.2, dt) || this.clock > 14) this.enter('sniff');
  }
  show({hero}, dt) {
    this.tired -= dt;
    const {aGait: g, aLook: k} = this.body, run = min(1, max(0, (this.speed - 2.8) / 2.5)), a = this.aside(hero.p);
    g[0] += this.speed * dt * lerp(7.5, 3.1, run);
    g[1] = min(1, this.speed / .8) * (1 - run);
    g[2] = run * .8;
    this.side = lerp(this.side, this.state === 'greet' && abs(a) < 2 ? a : 0, min(1, dt * 5));
    k[0] = this.down * .8;
    k[1] = this.side;
    k[2] = this.glad;
  }
}
