// The gazelles of the valley: how they look, how they move, and how a herd lives.
import {puppets} from './puppets.js';
import {lerp} from './world.js';
import {Walker} from './npc.js';

const {sin, cos, PI, abs, hypot, min, max, floor} = Math;
const PAINT = ['coat', 'face', 'ear', 'leg', 'dark', 'horn'];

// limbs: 0 body, 1 neck, 2 head, upper and lower legs: 3/4 5/6 in front, 7/8 9/10 behind, 11 tail
// aGait: x step phase, y walk 0..1, z gallop 0..1, w leap -1..1 (gathered .. stretched)
// aLook: x head down 0..1, y turn of the head, z male, w shade of the coat
const LIMBS = `
attribute vec4 aGait, aLook;
bool worn(){ return aTag.z<.5 || aLook.z>.5; }
vec3 about(vec3 v, vec3 o, float place, float a){ return spinX(v-o*place,a)+o*place; }
vec3 limb(vec3 v, float place){
  float l=aTag.x, ph=aGait.x, walk=aGait.y, run=aGait.z, leap=aGait.w, down=aLook.x;
  if(l>.5 && l<2.5){
    vec3 neck=vec3(0.,.6,-.3), nape=vec3(0.,.94,-.46);
    if(l>1.5){ v=about(v,nape,place,down*.95+.05*sin(uTime*2.1+ph)*down); v=spinY(v-nape*place,aLook.y*.6)+nape*place; }
    v=about(v,neck,place,-down*2.12-run*.35+.05*sin(ph*2.)*walk);
    v=spinY(v-neck*place,aLook.y*.5*(1.-down))+neck*place;
  } else if(l>2.5 && l<10.5){
    bool front=l<6.5; float side=mod(floor((l-3.)/2.),2.), lower=mod(l,2.)<.5?1.:0.;
    vec3 hip=front?vec3(0.,.55,-.268):vec3(0.,.56,.3), knee=front?vec3(0.,.325,-.263):vec3(0.,.318,.355);
    float a=ph+side*3.1416+(front?0.:1.7), g=ph+side*.45+(front?0.:2.6);
    float swing=mix(sin(a)*.42*walk,sin(g)*.95,run)+leap*(front?-.95:.85), bend=mix(max(0.,cos(a))*.75*walk,max(0.,cos(g))*1.5,run)+(front?max(0.,-leap)*1.5:-min(leap,0.)*.8);
    if(lower>.5) v=about(v,knee,place,front?bend:-bend);
    v=about(v,hip,place,-swing);
  } else if(l>10.5) v=about(v,vec3(0.,.63,.42),place,(.25+run*1.4)+.35*sin(uTime*9.+ph)*step(.6,sin(uTime*.9+ph)));
  return v;
}
// a tawny back, a dark band along the flank, a white belly and rump, white lines on the face
vec3 paint(vec3 p){
  vec3 tan=mix(vec3(.40,.215,.105),vec3(.30,.15,.075),aLook.w), white=vec3(.86,.80,.70), dark=vec3(.055,.035,.026);
  float k=aTag.y;
  if(k<.5){ if(aTag.x>.5) return mix(white,tan,smoothstep(-.02,.03,p.z+.325+(p.y-.6)*.5)); float belly=p.y+.05*(p.z-.1)*(p.z-.1); vec3 c=mix(white,mix(dark,tan,.35),smoothstep(.472,.488,belly)); c=mix(c,tan,smoothstep(.525,.548,belly)); return mix(c,white,smoothstep(.36,.385,p.z)*smoothstep(.12,.07,abs(p.x))); }
  if(k<1.5){ float line=smoothstep(.022,.03,abs(p.x))*smoothstep(-.47,-.5,p.z)*smoothstep(.905,.925,p.y); return mix(mix(tan*.9,white,smoothstep(.925,.905,p.y)),white,line*.8*step(p.y,.975)); }
  if(k<2.5) return tan*.95; if(k<3.5) return mix(white,tan*1.1,max(smoothstep(-.012,.012,abs(p.x)-.066)*.9+.1,smoothstep(.5,.58,p.y))); if(k<4.5) return dark; return vec3(.09,.075,.06);
}`;

export let Herd;
export async function loadGazelles() {
  Herd = await puppets({name: 'gazelles', most: 26, models: ['gazelle', 'horns'], paints: PAINT, limbs: LIMBS, each: {aGait: 4, aLook: 4}});
}

// ---------- a herd grazes on one meadow; when somebody comes near, all of them run to the next one ----------
export class Gazelle extends Walker {
  static first = 'graze';
  // `herd` is shared: { meadows: [[x, z], ...], at, alarm } ; `spread` is the place inside the herd
  constructor(stage, herd, floor, spread, r) {
    const [x, z] = herd.meadows[0], male = r() < .35, young = !male && r() < .25;
    super(stage.join({aGait: [r() * 6, 0, 0, 0], aLook: [1, 0, male ? 1 : 0, r()]}), {x: x + spread[0], z: z + spread[1], yaw: r() * 6, range: 130}, floor);
    Object.assign(this, {herd, spread, r, size: young ? .72 : male ? 1.12 : 1, down: 1, turnHead: 0, bound: 0, calm: 2 + r() * 6, nerve: r() * .5, meadow: 0});
    this.body.g.scale.setScalar(this.size * 1.12);
  }
  home() { const [x, z] = this.herd.meadows[this.herd.at]; return [x + this.spread[0], z + this.spread[1]]; }
  // the whole herd starts when the first one does
  frightened({hero, emit}) {
    const {herd} = this;
    if (this.near < 11 && abs(hero.p[1] - this.pos.y) < 7 && hypot(hero.v[0], hero.v[2]) > 3 && herd.alarm <= 0) {
      herd.at = (herd.at + 1) % herd.meadows.length;
      herd.alarm = 5;
      emit('stampede', this);
    }
    return this.meadow !== herd.at && herd.alarm < 5 - this.nerve;
  }
  graze(world, dt) {
    this.still(dt);
    this.down = lerp(this.down, 1, min(1, dt * 2.5));
    if (this.frightened(world)) return this.enter('flee');
    if (this.near < 26) return this.enter('watch');
    if (this.clock > this.calm) {
      const a = this.r() * 2 * PI, [x, z] = this.home();
      this.goal = [x + sin(a) * 3, z + cos(a) * 3];
      this.enter('wander');
    }
  }
  // head up, ears to the hero
  watch(world, dt) {
    this.still(dt);
    this.down = lerp(this.down, 0, min(1, dt * 7));
    if (this.frightened(world)) return this.enter('flee');
    if (this.near < 18) this.turn(world.hero.p, dt, 1.2);
    if (this.near > 30 || this.clock > 7 && this.near > 16) { this.calm = 2 + this.r() * 6; this.enter('graze'); }
  }
  wander(world, dt) {
    this.down = lerp(this.down, .55, min(1, dt * 2));
    if (this.frightened(world)) return this.enter('flee');
    if (this.near < 22) return this.enter('watch');
    if (!this.walk(...this.goal, .8, dt) || this.clock > 9) { this.calm = 3 + this.r() * 7; this.enter('graze'); }
  }
  // long bounds, sometimes straight up, as gazelles do
  flee(world, dt) {
    this.down = lerp(this.down, 0, min(1, dt * 9));
    const going = this.walk(...this.home(), 9.5 - this.nerve * 3, dt);
    this.bound = (this.bound + dt * (1.75 - this.size * .3)) % 1;
    const up = sin(this.bound * PI), high = (floor(this.clock * 1.45 + this.phase) % 3 === 0 ? 1 : .45) * min(1, this.speed / 5);
    this.pos.y = this.floor.height(this.pos.x, this.pos.z) + up * high * .95;
    this.leap = cos(this.bound * PI) * high;
    if (!going && this.clock > .5) { this.meadow = this.herd.at; this.leap = 0; this.pos.y = this.floor.height(this.pos.x, this.pos.z); this.enter('watch'); }
  }
  show({hero}, dt) {
    const {aGait: g, aLook: k} = this.body, gallop = this.state === 'flee' ? min(1, this.speed / 6) : 0, near = min(1, dt * 5);
    g[0] += this.speed * dt * (gallop ? 1.5 : 5.2) / this.size;
    g[1] = min(1, this.speed / .7) * (1 - gallop);
    g[2] = gallop * .75;
    g[3] = lerp(g[3], this.state === 'flee' ? this.leap || 0 : 0, near * 2);
    const a = this.aside(hero.p);
    this.turnHead = lerp(this.turnHead, this.state === 'watch' && abs(a) < 2.2 ? a : 0, near);
    k[0] = this.down;
    k[1] = this.turnHead;
    this.body.g.rotation.x = lerp(this.body.g.rotation.x, gallop * (this.leap || 0) * .28, near * 2);
  }
}
