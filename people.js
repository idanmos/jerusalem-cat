// People. One mesh draws everyone: the limbs move in the shader, and each person brings a pose, clothes and colours.
// The parts come from Blender (make.py --people), named limb_paint.
import * as T from './three.js';
import {bin} from './cat.js';
import {U, live} from './gfx.js';
import {lerp, readModels} from './world.js';
import {Walker} from './npc.js';

const {sin, cos, PI, min, max, floor} = Math;
const MOST = 48;       // people drawn at once
const PAINT = ['skin', 'top', 'low', 'hair', 'extra', 'shoe', 'fix', 'sleeve'];
const WEAR = ['person', 'short_hair', 'long_hair', 'skirt', 'apron', 'brim_hat', 'kippa', 'shopping', 'backpack', 'long_sleeves']; // the last is a colour, not a part
const PER_PERSON = {aPose: 4, aTop: 4, aLow: 3, aHair: 3, aSkin: 4, aExtra: 3};

// ---------- the shared body ----------
let shared;
export async function loadPeople() {
  const parts = readModels(await bin('people')), pos = [], nor = [], col = [], tag = [], idx = [];
  WEAR.forEach((wear, w) => {
    for (const [name, g] of Object.entries(parts[wear] || {})) {
      const [limb, paint] = name.split('_'), first = pos.length / 3;
      pos.push(...g.attributes.position.array);
      nor.push(...g.attributes.normal.array);
      col.push(...g.attributes.color.array);
      for (let i = first; i < pos.length / 3; i++) tag.push(+limb, PAINT.indexOf(paint), w);
      for (const i of g.index.array) idx.push(first + i);
    }
  });
  shared = {pos, nor, col, tag, idx};
}

// limbs: 0 trunk, 1 head, 2/3 left arm, 4/5 right arm, 6/7 left leg, 8/9 right leg.
// aPose: x step phase, y stride 0..1, z gesture (0..1 waves, 0..-1 works with the hands), w turn of the head. aTop.w: the head looks up.
const LIMBS = `
attribute vec3 aTag, aLow, aHair, aExtra; attribute vec4 aPose, aTop, aSkin;
vec3 spinX(vec3 v, float a){ float c=cos(a), s=sin(a); return vec3(v.x, v.y*c-v.z*s, v.y*s+v.z*c); }
vec3 spinY(vec3 v, float a){ float c=cos(a), s=sin(a); return vec3(v.x*c+v.z*s, v.y, v.z*c-v.x*s); }
vec3 spinZ(vec3 v, float a){ float c=cos(a), s=sin(a); return vec3(v.x*c-v.y*s, v.x*s+v.y*c, v.z); }
bool has(float k){ return mod(floor(aSkin.w/exp2(k)+.001),2.)>.5; }
bool worn(){ return aTag.z<.5 || has(aTag.z); }
// place: 1 for a point, 0 for a direction
vec3 limb(vec3 v, float place){
  float l=aTag.x, ph=aPose.x, st=aPose.y, wave=max(aPose.z,0.), work=max(-aPose.z,0.);
  if(l>.5 && l<1.5){ vec3 o=vec3(0.,1.5,0.)*place; v=spinY(spinX(v-o,aTop.w),aPose.w)+o; }
  else if(l>1.5 && l<5.5){
    float side=l<3.5?-1.:1., right=step(0.,side);
    vec3 sh=vec3(side*.19,1.4,0.)*place, el=vec3(side*.222,1.12,0.)*place;
    float up=-side*sin(ph)*.5*st*(1.-work)+work*(.55+.18*sin(uTime*2.3+ph+side)), bend=.14+.3*st+work*(.95+.2*sin(uTime*3.1+ph*2.+side));
    up=mix(up,2.75,wave*right); bend=mix(bend,.35,wave*right);
    if(mod(l,2.)>.5){ v=spinX(v-el,bend); if(right>.5) v=spinZ(v,sin(uTime*8.+ph)*.45*wave); v+=el; }
    v=spinX(v-sh,up)+sh;
  }
  else if(l>5.5){
    float side=l<7.5?1.:-1.;
    vec3 hip=vec3(0.,.92,0.)*place, knee=vec3(0.,.5,0.)*place;
    float a=ph+(side<0.?3.14159:0.);
    if(mod(l,2.)>.5) v=spinX(v-knee,-(.08+.85*max(0.,cos(a)))*st)+knee;
    v=spinX(v-hip,sin(a)*.5*st)+hip;
  }
  v.y-=place*.035*st*abs(sin(ph));
  return v;
}`;
function limbs(shader) {
  shader.vertexShader = shader.vertexShader.replace('#include <common>', '#include <common>\n' + LIMBS)
    .replace('#include <beginnormal_vertex>', '#include <beginnormal_vertex>\nobjectNormal=limb(objectNormal,0.);')
    .replace('#include <begin_vertex>', 'vec3 transformed=worn()?limb(position,1.):vec3(0.);')
    .replace('#include <color_vertex>', `#include <color_vertex>
      {float p=aTag.y; vColor.rgb*=p<.5?aSkin.rgb:p<1.5?aTop.rgb:p<2.5?aLow:p<3.5?aHair:p<4.5?aExtra:p<5.5?vec3(.035,.03,.028):p<6.5?vec3(1.):has(9.)?aTop.rgb:aSkin.rgb;}`);
}
let cloth, depth;
function materials() {
  if (cloth) return;
  cloth = new T.MeshStandardMaterial({vertexColors: true, roughness: .86});
  live(cloth, 'plain'); // adds light, haze and time around the usual chunks, so the limbs go in after it
  const lit = cloth.onBeforeCompile;
  cloth.onBeforeCompile = (s, r) => { lit(s, r); limbs(s); };
  cloth.customProgramCacheKey = () => 'people';
  depth = new T.MeshDepthMaterial({depthPacking: T.RGBADepthPacking});
  depth.onBeforeCompile = (s) => { s.uniforms.uTime = U.uTime; s.vertexShader = 'uniform float uTime;\n' + s.vertexShader; limbs(s); };
  depth.customProgramCacheKey = () => 'people-shadow';
}

// ---------- the crowd: people join it, and it draws those who are in sight ----------
export class Crowd {
  constructor() {
    materials();
    const g = new T.BufferGeometry(), {pos, nor, col, tag, idx} = shared;
    g.setAttribute('position', new T.Float32BufferAttribute(pos, 3));
    g.setAttribute('normal', new T.Float32BufferAttribute(nor, 3));
    g.setAttribute('color', new T.Float32BufferAttribute(col, 3));
    g.setAttribute('aTag', new T.Float32BufferAttribute(tag, 3));
    g.setIndex(idx);
    for (const [name, size] of Object.entries(PER_PERSON)) g.setAttribute(name, new T.InstancedBufferAttribute(new Float32Array(MOST * size), size).setUsage(T.DynamicDrawUsage));
    this.mesh = new T.InstancedMesh(g, cloth, MOST);
    Object.assign(this.mesh, {castShadow: true, receiveShadow: true, frustumCulled: false, customDepthMaterial: depth, count: 0});
    this.people = [];
  }
  join(looks) {
    const body = {g: new T.Object3D(), pose: [0, 0, 0, 0], up: 0, ...looks};
    this.people.push(body);
    return body;
  }
  draw() {
    const {attributes: a} = this.mesh.geometry;
    let n = 0;
    for (const p of this.people) {
      if (!p.g.visible || n === MOST) continue;
      p.g.updateMatrix();
      this.mesh.setMatrixAt(n, p.g.matrix);
      a.aPose.set(p.pose, n * 4);
      a.aTop.set([...p.top, p.up], n * 4);
      a.aLow.set(p.low, n * 3);
      a.aHair.set(p.hair, n * 3);
      a.aSkin.set([...p.skin, p.wear], n * 4);
      a.aExtra.set(p.extra, n * 3);
      n++;
    }
    this.mesh.count = n;
    this.mesh.visible = n > 0;
    this.mesh.instanceMatrix.needsUpdate = true;
    for (const name in PER_PERSON) a[name].needsUpdate = true;
  }
}

// ---------- how people of the city look ----------
const colours = (...hex) => hex.map((h) => new T.Color(h).toArray());
const SKIN = colours(0xe8b894, 0xd9a27a, 0xc48a62, 0xa06c48, 0x6e4a34, 0xefc6a6);
const HAIR = colours(0x1c1512, 0x2c1f18, 0x4a3222, 0x77543a, 0x9a9490, 0x14100f);
const TOPS = colours(0xf2efe8, 0x3e6c94, 0x8f2f2c, 0x4a6b4c, 0xd8b45a, 0x2a2e36, 0xb9c4cc, 0xc97b5a, 0x5e4a72, 0x7fa3a0);
const LOWS = colours(0x2a3550, 0x23262c, 0x6b5f4c, 0x8c8576, 0x3b4a63, 0x4a3a34);
const EXTRA = colours(0x2f6b4a, 0xb2402f, 0x274a78, 0x1b1c20, 0xd9d3c4, 0x9a6a3a);
const wearing = (...names) => names.reduce((sum, n) => sum + 2 ** WEAR.indexOf(n), 0);
function looks(r, vendor) {
  const pick = (list) => list[floor(r() * list.length)], woman = r() < .5, wear = [woman ? 'long_hair' : 'short_hair'];
  if (woman && r() < .5) wear.push('skirt');
  if (vendor) wear.push('apron');
  else if (r() < .4) wear.push('shopping');
  else if (r() < .3) wear.push('backpack');
  if (!woman && r() < .35) wear.push('kippa');
  else if (r() < .18) wear.push('brim_hat');
  if (r() < .6) wear.push('long_sleeves');
  return {skin: pick(SKIN), hair: pick(HAIR), top: pick(TOPS), low: pick(LOWS), extra: pick(EXTRA), wear: wearing(...wear), size: .92 + r() * .12};
}

// ---------- behaviour: everyone may notice the cat ----------
class Person extends Walker {
  constructor(crowd, place, floor, r, vendor = false) {
    const body = crowd.join(looks(r, vendor));
    super(body, {...place, range: 52}, floor);
    body.g.scale.setScalar(body.size);
    Object.assign(this, {r, gesture: 0, step: r() * 6, bored: 0, friendly: r() < .6, head: 0});
  }
  sees({hero}) { return this.bored <= 0 && this.near < 13 && hero.st !== 'carry'; }
  // stop, look up, and wave if that is their way
  notice(world, dt) {
    this.still(dt);
    this.turn(world.hero.p, dt, 3);
    this.gesture = lerp(this.gesture, this.friendly && this.clock > .5 && this.clock < 3 ? 1 : 0, min(1, dt * 6));
    if (this.clock > 3.6 || this.near > 18) { this.bored = 9 + this.r() * 8; this.enter(this.constructor.first); }
  }
  spot(world) { world.emit('spotted', this); this.enter('notice'); }
  show({hero}, dt) {
    this.bored -= dt;
    this.step += this.speed * dt * 4.1 / this.body.size;
    const watching = this.state === 'notice', aside = this.aside(hero.p), k = min(1, dt * 5);
    this.head = lerp(this.head, watching ? max(-1, min(1, aside)) : sin(this.clock * .7 + this.phase) * .35, k);
    this.body.up = lerp(this.body.up, watching ? min(.6, Math.atan2(hero.p[1] - this.pos.y - 1.5, max(1, this.near))) : 0, k);
    this.body.pose = [this.step, min(1, this.speed / 1.25), this.gesture, this.head];
  }
}

// a seller: arranges the goods, looks around, greets the cat
export class Vendor extends Person {
  static first = 'tend';
  constructor(crowd, place, floor, r) { super(crowd, place, floor, r, true); this.post = place.yaw; }
  tend(world, dt) {
    if (this.sees(world)) return this.spot(world);
    const away = floor(this.clock / 5 + this.phase) % 3 === 0; // a look at the lane, between the fruit
    this.turn([this.pos.x - sin(this.post) * (away ? 1 : -1), 0, this.pos.z - cos(this.post) * (away ? 1 : -1)], dt, 2.5);
    this.gesture = lerp(this.gesture, away ? 0 : -1, min(1, dt * 4));
  }
}

// someone on their balcony: leans on the rail, takes a few steps, watches the street
export class Neighbour extends Person {
  static first = 'lean';
  constructor(crowd, place, floor, r) { super(crowd, place, floor, r); this.post = place; }
  lean(world, dt) {
    this.still(dt);
    if (this.sees(world)) return this.spot(world);
    this.turn([this.pos.x - sin(this.post.yaw), 0, this.pos.z - cos(this.post.yaw)], dt, 2.5);
    this.gesture = lerp(this.gesture, -.7, min(1, dt * 3));
    if (this.clock > 6 + this.phase) { this.goal = this.post.along((this.r() - .5) * .8); this.enter('pace'); }
  }
  pace(world, dt) {
    this.gesture = lerp(this.gesture, 0, min(1, dt * 4));
    if (!this.walk(...this.goal, .7, dt) || this.clock > 4) this.enter('lean');
  }
}

// someone on their way: walks, stops for a moment, and walks on
export class Passer extends Person {
  static first = 'pause';
  pause(world, dt) {
    this.still(dt);
    if (this.sees(world)) return this.spot(world);
    this.gesture = lerp(this.gesture, 0, min(1, dt * 4));
    if (this.clock > 1 + this.phase * .5) { this.goal = this.wayOn(); this.enter(this.goal ? 'stroll' : 'pause'); }
  }
  stroll(world, dt) {
    if (this.sees(world)) return this.spot(world);
    if (!this.walk(...this.goal, 1.25, dt) || this.clock > 30) this.enter('pause');
  }
  // the longest clear line out of a few guesses
  wayOn() {
    let best = null, most = 2;
    for (let i = 0; i < 7; i++) {
      const a = this.r() * 2 * PI, x = sin(a), z = cos(a);
      let d = 0;
      while (d < 22 && this.floor.holds(this.pos.x + x * (d + .6), this.pos.z + z * (d + .6))) d += .6;
      if (d > most) { most = d; best = [this.pos.x + x * d * .9, this.pos.z + z * d * .9]; }
    }
    return best;
  }
}
