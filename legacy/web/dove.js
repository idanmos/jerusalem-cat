// The dove that leads the way: every feather of the first game's bird, in white, with a flight of its own.
import * as T from './three.js';
import './bird.js';
import {lighter} from './scatter.js';
const {sin,cos,PI,min,max,hypot,exp}=Math,lerp=(a,b,t)=>a+(b-a)*t,cl=(v,a,b)=>max(a,min(b,v));
export function makeDove(){
 const b=window.__bird.build(T),g=new T.Group;g.add(b);b.head.scale.setScalar(1.18);
 b.traverse(o=>{if(o.geometry?.index?.count>9e3)o.geometry=lighter(o.geometry,34); // it never comes closer than a few steps
  if(o.material){o.material.envMapIntensity=1;if(o.material.map){o.material.emissive?.set?.(0xffffff);o.material.emissiveMap=o.material.map;o.material.emissiveIntensity=.1}}});
 g.scale.setScalar(.62);const S={x:0,y:0,z:0,h:0,pitch:.1,bank:0,v:9,beat:1,ph:0,fold:0,legs:0,brake:0,stand:0,raise:0,walk:0,stride:0,crouch:0};
 const v=new T.Vector3,o=new T.Vector3;let h=0,beat=1,glide=0,climb=0;
 return{g,S,
  // fly towards a point like something with weight: it speeds up, banks into the turn and glides when it sinks
  fly(dt,to,t,o2={}){const p=g.position;o.copy(to).sub(p);const d=o.length();if(d>45){p.copy(to);v.set(0,0,0)}
   v.addScaledVector(o,dt*(o2.k||9));v.multiplyScalar(exp(-dt*(o2.c||4.2)));p.addScaledVector(v,dt);const sp=hypot(v.x,v.z),wh=sp>.6?Math.atan2(-v.x,-v.z):(o2.h??h);let dh=(wh-h+PI*5)%(2*PI)-PI;const tr=cl(dh*5,-3.4,3.4);h+=tr*dt;
   S.bank=lerp(S.bank,cl(-tr*.24,-.7,.7),min(1,dt*6));climb=lerp(climb,v.y,min(1,dt*4));glide=climb<-.4&&sp>4?1:0;beat=lerp(beat,o2.heavy?1.15:glide?.12:cl(.55+climb*.12+(sp<3?.45:0),.4,1.1),min(1,dt*5));
   S.beat=beat;S.ph+=dt*(o2.heavy?34:25);S.pitch=lerp(S.pitch,cl(climb*.05+(sp<3?.42:.06),-.35,.6),min(1,dt*5));S.brake=lerp(S.brake,sp<2.4?.55:0,min(1,dt*4));S.legs=o2.heavy?.75:0;S.v=sp+8;S.h=0;S.fold=0;g.rotation.y=h;window.__bird.pose(b,S,t)}}}
