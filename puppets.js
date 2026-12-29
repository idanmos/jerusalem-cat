// Many moving bodies drawn as one mesh. The parts come from Blender, named limb_paint; the limbs move in the shader,
// and every body brings its own numbers (a pose, colours). People and gazelles are both made this way.
import * as T from './three.js';
import {U, live} from './gfx.js';
import {readModels} from './world.js';
import {bin} from './cat.js';

const SPIN = `attribute vec3 aTag;
vec3 spinX(vec3 v, float a){ float c=cos(a), s=sin(a); return vec3(v.x, v.y*c-v.z*s, v.y*s+v.z*c); }
vec3 spinY(vec3 v, float a){ float c=cos(a), s=sin(a); return vec3(v.x*c+v.z*s, v.y, v.z*c-v.x*s); }
vec3 spinZ(vec3 v, float a){ float c=cos(a), s=sin(a); return vec3(v.x*c-v.y*s, v.x*s+v.y*c, v.z); }
`;

const files = {}, models_ = (file) => files[file] ||= bin(file);

// file: the models, a/<file>.txt ; name: also the file, when it has one of its own ; most: how many are drawn at once
// models: which models of the file to use, in order ; paints: the names of the paints, in order
// each: the numbers of one body, as {attribute: size}
// skin: instead of `paint`, for a coat with a fine pattern: GLSL with `vec3 skin(vec3 rest, vec3 tag)`, drawn for every point of the picture
// limbs: GLSL with `vec3 limb(vec3 v, float place)` (place is 1 for a point, 0 for a direction), `bool worn()` and `vec3 paint(vec3 rest)`
export async function puppets({name, file = name, most, models, paints, each, limbs, skin}) {
  const parts = readModels(await models_(file)), pos = [], nor = [], col = [], tag = [], idx = [];
  models.forEach((model, m) => {
    for (const [part, g] of Object.entries(parts[model] || {})) {
      const [limb, paint] = part.split('_'), first = pos.length / 3;
      pos.push(...g.attributes.position.array);
      nor.push(...g.attributes.normal.array);
      col.push(...g.attributes.color.array);
      for (let i = first; i < pos.length / 3; i++) tag.push(+limb, paints.indexOf(paint), m);
      for (const i of g.index.array) idx.push(first + i);
    }
  });
  const move = (s, coated) => {
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\n' + SPIN + limbs)
      .replace('#include <beginnormal_vertex>', '#include <beginnormal_vertex>\nobjectNormal=limb(objectNormal,0.);')
      .replace('#include <begin_vertex>', 'vec3 transformed=worn()?limb(position,1.):vec3(0.);')
      .replace('#include <color_vertex>', '#include <color_vertex>\n' + (!skin ? 'vColor.rgb*=paint(position);' : coated ? 'vRest=position; vTag=aTag;' : ''));
    if (!skin || !coated) return;
    s.vertexShader = 'varying vec3 vRest; flat varying vec3 vTag;\n' + s.vertexShader;
    s.fragmentShader = s.fragmentShader.replace('void main() {', 'varying vec3 vRest; flat varying vec3 vTag;\n' + skin + '\nvoid main() {')
      .replace('#include <color_fragment>', '#include <color_fragment>\ndiffuseColor.rgb*=skin(vRest,vTag);');
  };
  const coat = live(new T.MeshStandardMaterial({vertexColors: true, roughness: .86}), 'plain'), lit = coat.onBeforeCompile;
  coat.onBeforeCompile = (s, r) => { lit(s, r); move(s, true); }; // light and haze first: they wrap the usual chunks
  coat.customProgramCacheKey = () => name;
  const depth = new T.MeshDepthMaterial({depthPacking: T.RGBADepthPacking});
  depth.onBeforeCompile = (s) => { s.uniforms.uTime = U.uTime; s.vertexShader = 'uniform float uTime;\n' + s.vertexShader; move(s); };
  depth.customProgramCacheKey = () => name + '-shadow';

  // a stage of its own for every neighbourhood: bodies join it, and it draws those in sight
  return class Stage {
    constructor() {
      const g = new T.BufferGeometry(), set = (n, list) => g.setAttribute(n, new T.Float32BufferAttribute(list, 3));
      set('position', pos); set('normal', nor); set('color', col); set('aTag', tag);
      g.setIndex(idx);
      for (const [n, size] of Object.entries(each)) g.setAttribute(n, new T.InstancedBufferAttribute(new Float32Array(most * size), size).setUsage(T.DynamicDrawUsage));
      this.mesh = Object.assign(new T.InstancedMesh(g, coat, most), {castShadow: true, receiveShadow: true, frustumCulled: false, customDepthMaterial: depth, count: 0});
      this.bodies = [];
    }
    // a body is any object with the numbers of `each`; it gets a place `g` to stand on
    join(body) { body.g = new T.Object3D(); this.bodies.push(body); return body; }
    draw() {
      const {attributes: a} = this.mesh.geometry;
      let n = 0;
      for (const b of this.bodies) {
        if (!b.g.visible || n === most) continue;
        b.g.updateMatrix();
        this.mesh.setMatrixAt(n, b.g.matrix);
        for (const k in each) a[k].set(b[k], n * each[k]);
        n++;
      }
      this.mesh.count = n;
      this.mesh.visible = n > 0;
      this.mesh.instanceMatrix.needsUpdate = true;
      for (const k in each) a[k].needsUpdate = true;
    }
  };
}
