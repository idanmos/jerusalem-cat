// The big animals of the zoo: how each kind is built, painted and moves, and what it does in its yard.
import {puppets} from './puppets.js';
import {quadruped} from './quadruped.js';
import {lerp} from './world.js';
import {Walker} from './npc.js';

const {sin, cos, PI, abs, min, hypot} = Math;
const PAINT = ['coat', 'face', 'ear', 'leg', 'dark', 'horn', 'mane'];
const TAIL = ([y, z]) => `spinZ(v-vec3(0.,${y},${z})*place,sin(uTime*1.7+ph)*.22)+vec3(0.,${y},${z})*place`;

// a trunk bends more and more towards its tip: aLook.z from hanging to raised
const TRUNK = `
vec3 trunk(vec3 v, float place, float ph, float up, float side){
  vec3 root=vec3(0.,1.02,-.96), nape=vec3(0.,1.2,-.55);
  float t=clamp((1.02-position.y)/.85,0.,1.), a=t*(up*2.3+.16*sin(uTime*.9+ph));
  v=spinX(v-root*place,a)+root*place; v=spinZ(v-root*place,t*.18*sin(uTime*.63+ph*2.))+root*place;
  return spinY(v-nape*place,side*.6)+nape*place;
}`;
// the nearest and the second nearest of scattered points: patches with a line between them
const CELLS = `
vec3 h3(vec3 p){ return fract(sin(vec3(dot(p,vec3(127.1,311.7,74.7)),dot(p,vec3(269.5,183.3,246.1)),dot(p,vec3(113.5,271.9,124.6))))*43758.5453); }
float gap(vec3 p){ vec3 i=floor(p), f=p-i; float a=9., b=9.; for(int x=-1;x<2;x++)for(int y=-1;y<2;y++)for(int z=-1;z<2;z++){ vec3 g=vec3(x,y,z); float d=length(g+h3(i+g)-f); if(d<a){ b=a; a=d; } else b=min(b,d); } return b-a; }`;

// at, wag, bow: see quadruped.js. scale: real size over the size of the model. pace: metres a second; stride: steps to a metre
// eats: how low the head goes; skin: the coat, from the point `p` of the resting body and its paint `k`
const KINDS = {
  elephant: {
    at: {neck: [1.1, -.45], nape: [1.2, -.55], hips: [[1, -.38], [.98, .43]], knees: [[.52, -.37], [.52, .415]]}, bow: .2, most: 5, scale: 1.95, pace: .9, stride: 1.35, eats: .3,
    before: TRUNK, wag: `(l<11.5?${TAIL([1.1, .63])}:trunk(v,place,ph,aLook.z,aLook.y))`,
    skin: `vec3 c=vec3(.19,.165,.15)*(.78+.34*vn(p.zy*9.)+.16*vn(p.xy*60.)); if(k>1.5&&k<2.5||l>11.5) c=mix(c,vec3(.36,.24,.20),.34*vn(p.zy*30.)); if(k>3.5) c=l<2.5?vec3(.02):vec3(.13,.11,.1); return c*mix(.75,1.,smoothstep(0.,.5,p.y));`,
  },
  giraffe: {
    at: {neck: [1.14, -.2], nape: [1.92, -.56], hips: [[1.02, -.22], [.98, .27]], knees: [[.54, -.21], [.525, .315]]}, bow: .5, most: 5, scale: 2.4, pace: 1.3, stride: 1.1, eats: .5,
    before: '', wag: TAIL([1.07, .34]),
    skin: `vec3 pale=vec3(.70,.52,.32), spot=mix(vec3(.34,.15,.055),vec3(.20,.085,.035),vn(p.zy*7.)); float size=l>.5&&l<1.5?12.:l>1.5?20.:8.5; float s=smoothstep(.07,.13,gap(p*size)); if(k>.5&&k<1.5) s*=.35*smoothstep(-.66,-.6,p.z); if(k>2.5&&k<3.5) s*=smoothstep(.42,.66,p.y); if(k>1.5&&k<2.5) s=0.; if(k>5.5) return vec3(.26,.11,.05); if(k>3.5) return vec3(.045,.03,.025); return mix(pale,spot,s);`,
  },
  zebra: {
    at: {neck: [1, -.24], nape: [1.38, -.55], hips: [[.93, -.27], [.94, .4]], knees: [[.49, -.26], [.52, .445]]}, bow: 1.45, most: 7, scale: 1.05, pace: 1.1, stride: 2.4, eats: 1,
    before: '', wag: TAIL([1.12, .53]),
    skin: `vec3 white=vec3(.80,.76,.70), black=vec3(.028,.024,.024); float w=.35*vn(p.zy*6.), s; if(l<.5) s=sin(p.z*46.+(p.y-.9)*(p.z>.2?-26.:3.)+w*4.); else if(l<1.5) s=sin((p.y*.75-p.z*.66)*62.+w*3.); else if(l<2.5) s=sin(p.y*70.+abs(p.x)*60.+w*3.); else s=sin(p.y*72.+w*5.); if(k>1.5&&k<2.5) s=p.y>1.56?1.:-1.; if(k>5.5) s=sin((p.y*.75-p.z*.66)*62.+w*3.); if(k>3.5&&k<5.) return black; float dark=smoothstep(-.12,.12,s); if(l<.5) dark*=smoothstep(.69,.75,p.y); if(k>.5&&k<1.5) dark=max(dark,smoothstep(-.88,-.93,p.z)); return mix(white,black,dark);`,
  },
  rhino: {
    at: {neck: [1.08, -.48], nape: [1, -.76], hips: [[.9, -.42], [.92, .62]], knees: [[.42, -.4], [.44, .655]]}, bow: .5, most: 3, scale: 1.2, pace: .8, stride: 1.9, eats: 1,
    before: '', wag: TAIL([1.1, .88]),
    skin: `vec3 c=vec3(.30,.27,.235)*(.74+.4*vn(p.zy*7.)+.14*vn(p.xy*50.)); c=mix(c,vec3(.33,.22,.13),.5*smoothstep(.55,.1,p.y)); if(k>4.5) c=vec3(.21,.18,.14); if(k>3.5&&k<4.5) c=l<2.5?vec3(.02):c*.6; return c;`,
  },
  flamingo: {
    at: {neck: [.88, -.13], nape: [1.38, -.24], hips: [[.8, 0], [.8, 0]], knees: [[.44, .03], [.44, .03]]}, bow: 2.5, most: 16, scale: 1, pace: .5, stride: 3.6, eats: 1, wades: true,
    before: '', wag: 'v',
    skin: `if(k>3.5&&k<4.5) return vec3(.025); if(k>1.5&&k<2.5) return vec3(.80,.50,.44); if(k>2.5) return vec3(.78,.30,.27); vec3 c=mix(vec3(.88,.56,.50),vec3(.86,.30,.25),smoothstep(.1,.9,vn(p.zy*vec2(16.,34.)))*(l<.5?.8:.25)); return c;`,
  },
};

let stages;
// loaded once, and only for a place that has them
export const loadBeasts = () => stages ||= Promise.all(Object.entries(KINDS).map(async ([kind, o]) => {
  o.Stage = await puppets({
    name: kind, file: 'beasts', most: o.most, models: [kind], paints: PAINT, each: {aGait: 4, aLook: 4},
    limbs: o.before + quadruped(o.at, o.wag, o.bow) + 'bool worn(){ return true; }',
    skin: CELLS + `vec3 skin(vec3 p, vec3 tag){ float l=tag.x, k=tag.y; ${o.skin} }`,
  });
}));
export const beastStage = (kind) => new KINDS[kind].Stage();

// ---------- it eats, walks about in its yard, and lifts its head to look at the cat that runs by ----------
export class Beast extends Walker {
  static first = 'eat';
  constructor(kind, stage, place, floor, yard, r) {
    super(stage.join({aGait: [r() * 6, 0, 0, 0], aLook: [0, 0, 0, r()]}), {...place, range: 170}, floor);
    const young = r() < .22;
    Object.assign(this, {kind: KINDS[kind], yard, r, low: 0, side: 0, up: 0, patience: 2 + r() * 8, seen: 0});
    this.size = this.kind.scale * (young ? .62 : .93 + r() * .14);
    this.body.g.scale.setScalar(this.size);
  }
  curious({hero}) { return this.seen <= 0 && this.near < this.yard.r + 14 && hypot(hero.v[0], hero.v[2]) > 2; }
  eat(world, dt) {
    this.still(dt);
    this.low = lerp(this.low, this.kind.eats, min(1, dt * 1.6));
    if (this.curious(world)) return this.enter('look');
    if (this.clock > this.patience) {
      const a = this.r() * 2 * PI, d = Math.sqrt(this.r()) * this.yard.r;
      this.goal = [this.yard.x + sin(a) * d, this.yard.z + cos(a) * d];
      if (this.floor.holds(...this.goal)) this.enter('stroll');
    }
  }
  stroll(world, dt) {
    this.low = lerp(this.low, .12, min(1, dt * 1.6));
    if (!this.walk(...this.goal, this.kind.pace, dt) || this.clock > 16) { this.patience = 3 + this.r() * 9; this.enter('eat'); }
  }
  look(world, dt) {
    this.still(dt);
    this.low = lerp(this.low, 0, min(1, dt * 3));
    if (abs(this.aside(world.hero.p)) > .9) this.turn(world.hero.p, dt, .5);
    if (this.clock > 5 || this.near > this.yard.r + 24) { this.seen = 7 + this.r() * 6; this.enter('eat'); }
  }
  // slow and heavy: big bodies do not spin round
  walk(x, z, top, dt) {
    const from = this.yaw, more = super.walk(x, z, top, dt), turn = (this.yaw - from + PI * 5) % (2 * PI) - PI, most = 1.1 * dt;
    if (abs(turn) > most) this.yaw = from + Math.sign(turn) * most;
    return more;
  }
  show({hero}, dt) {
    this.seen -= dt;
    const {aGait: g, aLook: k} = this.body, a = this.aside(hero.p), looks = this.state === 'look', near = min(1, dt * 2.5);
    g[0] += this.speed * dt * this.kind.stride * 2.4 / (this.size / this.kind.scale);
    g[1] = min(1, this.speed / (this.kind.pace * .5));
    this.side = lerp(this.side, looks && abs(a) < 1.7 ? a : 0, near);
    this.up = lerp(this.up, looks ? 1 : 0, near * .7);
    k[0] = this.low;
    k[1] = this.side;
    k[2] = this.up;
  }
}
