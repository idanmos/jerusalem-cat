// An evening after rain. The light of every lamp is worked out once, while the place loads, and painted on a picture of the
// ground from above: how strong, and at what height the lamp hangs, for the lamps of the roofs and for those of the street.
// So a hundred lamps cost a weak phone no more than one look at that picture. Puddles mirror them from the same picture.
import * as T from './three.js';
import {U} from './gfx.js';
import {Bins, rng} from './world.js';
import {CITY, inside} from './city.js';

const {min, max, hypot, floor, ceil, exp, sqrt, sin, cos, PI, abs} = Math;
const SIDE = 1024, LOW = -40, TALL = 80; // points of the picture along one side; the heights it can tell, in metres

// `lamps` is [{x, y, z, power, reach, street}]
function paint(lamps) {
  const x0 = min(...lamps.map((l) => l.x)) - 24, z0 = min(...lamps.map((l) => l.z)) - 24, size = max(max(...lamps.map((l) => l.x)) - x0, max(...lamps.map((l) => l.z)) - z0) + 24, unit = size / SIDE;
  const sum = [0, 1].map(() => ({light: new Float32Array(SIDE * SIDE), high: new Float32Array(SIDE * SIDE)}));
  for (const l of lamps) {
    const {light, high} = sum[l.street ? 1 : 0], far = l.reach * 2.4, a = floor((l.x - far - x0) / unit), b = ceil((l.x + far - x0) / unit), c = floor((l.z - far - z0) / unit), d = ceil((l.z + far - z0) / unit);
    for (let j = max(0, c); j < min(SIDE, d); j++) for (let i = max(0, a); i < min(SIDE, b); i++) {
      const e = ((i + .5) * unit + x0 - l.x) ** 2 + ((j + .5) * unit + z0 - l.z) ** 2, v = l.power * (exp(-e / (l.reach * l.reach)) + .9 * exp(-e / .7)), k = j * SIDE + i;
      light[k] += v; high[k] += v * l.y;
    }
  }
  const data = new Uint8Array(SIDE * SIDE * 4);
  for (let k = 0; k < SIDE * SIDE; k++) sum.forEach(({light, high}, s) => {
    data[k * 4 + s * 2] = min(255, sqrt(light[k] / 4) * 255);
    data[k * 4 + s * 2 + 1] = light[k] > 1e-4 ? (high[k] / light[k] - LOW) / TALL * 255 : 0;
  });
  const t = new T.DataTexture(data, SIDE, SIDE);
  t.magFilter = t.minFilter = T.LinearFilter; t.needsUpdate = true;
  U.uLamps.value?.dispose();
  U.uLamps.value = t;
  U.uLampsAt.value.set(x0, z0, 1 / size);
}

const halo = new T.ShaderMaterial({uniforms: {k: {value: 800}, uTime: U.uTime}, transparent: true, depthWrite: false, blending: T.AdditiveBlending,
  vertexShader: 'attribute vec4 color;attribute float size;uniform float k,uTime;varying vec4 c;void main(){c=color;c.a*=.93+.07*sin(uTime*2.3+position.x*3.);vec4 v=viewMatrix*modelMatrix*vec4(position,1.);gl_PointSize=min(k*size/-v.z,190.);c.a*=smoothstep(.8,3.,-v.z);gl_Position=projectionMatrix*v;}',
  fragmentShader: 'varying vec4 c;void main(){float r=length(gl_PointCoord-.5)*2.;float a=pow(max(1.-r,0.),2.6)*.55+smoothstep(.16,.08,r)*.9;gl_FragColor=vec4(c.rgb*a*c.a,1.);}'});
// every lamp in the wet floor under it: a streak of light that lies where a mirror would show the lamp, bright in the puddles and
// faint between them. `at` is the lamp, `flat` the height of its floor, `edge` and `turn` the roof it may not leave
const mirror = new T.ShaderMaterial({side: T.DoubleSide, uniforms: {uNoise: U.uNoise, uTime: U.uTime}, transparent: true, depthWrite: false, blending: T.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3,
  vertexShader: `attribute vec4 at,edge;attribute vec3 tint;attribute vec2 turn;attribute float flat_;varying vec2 q,w,o,e;varying vec3 c;varying float f;
void main(){float h=at.y-flat_,H=cameraPosition.y-flat_;vec2 d=cameraPosition.xz-at.xz;float l=max(length(d),.01);d/=l;vec2 p=at.xz+d*l*h/(h+max(H,.1));float far=distance(cameraPosition,vec3(p.x,flat_,p.y));
 q=position.xy;p+=d*q.y*at.w*(1.1+far*.1)+vec2(-d.y,d.x)*q.x*at.w*(.34+far*.012);w=p;vec2 k=p-edge.xy;o=vec2(k.x*turn.x-k.y*turn.y,k.x*turn.y+k.y*turn.x);e=edge.zw;c=tint;
 float up=max(H,0.)/far;f=(.22+.78*pow(1.-up,3.))*smoothstep(70.,30.,far)*step(.4,H);gl_Position=projectionMatrix*viewMatrix*vec4(p.x,flat_+.02,p.y,1.);}`,
  fragmentShader: `uniform sampler2D uNoise;uniform float uTime;varying vec2 q,w,o,e;varying vec3 c;varying float f;
void main(){if(abs(o.x)>e.x||abs(o.y)>e.y)discard;float pool=smoothstep(.5,.56,texture2D(uNoise,w*.36*.015625).g),n=texture2D(uNoise,(w*7.+vec2(0.,uTime*.25))*.015625).r;
 float x=q.x+(n-.5)*.9*abs(q.y),a=exp(-x*x*9.)*pow(max(1.-abs(q.y),0.),1.4)*(.55+.9*n);gl_FragColor=vec4(c*a*f*mix(.9,5.,pool),1.);}`});
const bulb = new T.MeshBasicMaterial({vertexColors: true, fog: false});

export class Evening {
  constructor(L, group, seed) {
    const r = rng(seed), wood = new Bins, lamps = [], shine = [], tints = [0xffb45a, 0xffc070, 0xff9f48], D = CITY.lv[L.lv];
    const light = (x, y, z, o = {}) => {
      if (o.power !== 0) lamps.push({x, y, z, power: .17, reach: 2.7, ...o});
      shine.push({x, y, z, size: o.size || .34, flat: o.flat, roof: o.roof, color: new T.Color(o.tint ?? tints[floor(r() * 3)])});
    };
    // bulbs on a wire along one side of a roof, from pole to pole
    for (const q of L.plats) {
      if (q.kind !== 'roof' || q.side || q.hall || q.hx < 2.4 || q.hz < 3.4 || q === L.goal) continue;
      const both = q.hz > 5.5 ? [-1, 1] : [r() < .5 ? -1 : 1];
      for (const s of both) {
        const lx = s * (q.hx - .16), n = max(5, floor(q.hz * 2 / 1.15)), at = (lz) => [q.x + lx * q.c + lz * q.s, q.z - lx * q.s + lz * q.c], ends = [-q.hz + .3, q.hz - .3];
        for (const lz of ends) { const [x, z] = at(lz); wood.geo(new T.CylinderGeometry(.035, .045, 2.7, 8), new T.Matrix4().makeTranslation(x, q.y + 1.35, z), 0x4b3a2c, 'wood'); }
        const wire = [];
        for (let i = 0; i <= n; i++) {
          const t = i / n, [x, z] = at(ends[0] + (ends[1] - ends[0]) * t), y = q.y + 2.62 - 2.2 * t * (1 - t);
          wire.push(new T.Vector3(x, y, z));
          if (i && i < n) light(x, y - .1, z, {power: i % 2 ? .2 : 0, flat: q.y, roof: q});
        }
        wood.geo(new T.TubeGeometry(new T.CatmullRomCurve3(wire), n * 2, .009, 4), new T.Matrix4(), 0x1c1a19, 'wood');
      }
    }
    // the covered street: a row of white lamps under its ridge
    for (const f of L.fx) if (f.t === 'hall') for (let k = -1; k <= 1; k++) { const d = k * f.len * .3; light(f.x + d * sin(f.yaw), f.y + 1.2, f.z + d * cos(f.yaw), {power: .62, reach: 4.2, size: .6, tint: 0xffe2b0, flat: f.floor}); }
    // lamps of the street, on both sides of the way
    const free = (x, z) => !D.b.some(({p}) => hypot(p[0][0] - x, p[0][1] - z) < 40 && inside(p, x, z));
    let last = -99;
    L.route.forEach((q, i) => {
      const next = L.route[i + 1];
      if (!next || L.S[i] - last < 13) return;
      last = L.S[i];
      const l = hypot(next[0] - q[0], next[2] - q[2]) || 1, nx = -(next[2] - q[2]) / l, nz = (next[0] - q[0]) / l;
      for (const s of [-1, 1]) for (const d of [6, 8, 10.5, 13, 16]) {
        const x = q[0] + nx * d * s, z = q[2] + nz * d * s, y = L.ground.at(x, z);
        if (!free(x, z) || L.plats.some((o) => hypot(o.x - x, o.z - z) < max(o.hx, 2) + 1)) continue;
        wood.geo(new T.CylinderGeometry(.05, .08, 4.6, 8), new T.Matrix4().makeTranslation(x, y + 2.3, z), 0x2f3230, 'plain');
        wood.geo(new T.CylinderGeometry(.26, .12, .34, 6), new T.Matrix4().makeTranslation(x, y + 4.7, z), 0x2f3230, 'plain');
        light(x, y + 4.5, z, {power: .8, reach: 5.6, size: 1.3, street: true, tint: 0xffc68a, flat: y});
        break;
      }
    });
    paint(lamps);
    // the bulbs themselves in one draw, and their halos in another
    const one = new T.SphereGeometry(.055, 8, 6), n = shine.length, bulbs = new T.InstancedMesh(one, bulb, n), m = new T.Matrix4();
    one.setAttribute('color', new T.Float32BufferAttribute(new Float32Array(one.attributes.position.count * 3).fill(1), 3));
    shine.forEach((o, i) => { const k = o.size > 1 ? 3 : o.size > .5 ? 2 : 1; bulbs.setMatrixAt(i, m.makeScale(k, k, k).setPosition(o.x, o.y, o.z)); bulbs.setColorAt(i, new T.Color(o.color).multiplyScalar(3.2)); });
    bulbs.computeBoundingSphere();
    const g = new T.BufferGeometry;
    g.setAttribute('position', new T.Float32BufferAttribute(shine.flatMap((o) => [o.x, o.y, o.z]), 3));
    g.setAttribute('color', new T.Float32BufferAttribute(shine.flatMap((o) => [...o.color.toArray(), .8]), 4));
    g.setAttribute('size', new T.Float32BufferAttribute(shine.map((o) => o.size * 3.6), 1));
    const glow = new T.Points(g, halo);
    glow.frustumCulled = false; glow.renderOrder = 5;
    const quad = new T.InstancedBufferGeometry, put = (name, size, f) => quad.setAttribute(name, new T.InstancedBufferAttribute(new Float32Array(shine.flatMap(f)), size));
    quad.setAttribute('position', new T.Float32BufferAttribute([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0], 3)); quad.setIndex([0, 1, 2, 0, 2, 3]);
    put('at', 4, (o) => [o.x, o.y, o.z, .5 + o.size]); put('flat_', 1, (o) => o.flat); put('tint', 3, (o) => o.color.clone().multiplyScalar(o.size > .5 ? 1.5 : 1).toArray());
    put('edge', 4, ({roof: q, x, z}) => q ? [q.x, q.z, q.hx, q.hz] : [x, z, 30, 30]); put('turn', 2, ({roof: q}) => q ? [q.c, q.s] : [1, 0]);
    quad.instanceCount = n;
    const glints = new T.Mesh(quad, mirror);
    glints.frustumCulled = false; glints.renderOrder = 4;
    group.add(wood.mesh(), bulbs, glints, glow);
    this.lamps = lamps;
    this.age = 0; this.close = [];
  }
  // the lamps closest to the cat shine on it for real; they are looked for a few times a second
  near(p, eye) {
    if (this.age++ % 12 === 0) this.close = this.lamps.map((l) => [hypot(l.x - p[0], (l.y - p[1] - 1.5) * 1.5, l.z - p[2]), l]).filter(([d]) => d < 12).sort((a, b) => a[0] - b[0]).slice(0, 1).map(([d, l]) => ({fx: l.x, fy: l.y - .8, fz: l.z, a: min(1, 5 / (d + 1))}));
    // and a little of all their light together, from where the player looks, so that the cat is never only a shadow
    return [...this.close, {fx: p[0] + (eye.x - p[0]) * .35, fy: p[1] + 1.3, fz: p[2] + (eye.z - p[2]) * .35, a: .62}];
  }
  static size(k) { halo.uniforms.k.value = k; }
}
