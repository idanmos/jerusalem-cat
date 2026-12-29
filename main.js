// The game: screens, camera, light, collecting, album and postcards.
import * as T from './three.js';
import {lantern,picture} from './shuk.js';
import {carMesh,poseCar} from './trains.js';
import {LEVELS,PALS,U,M,materials,Bins,parts,box,plan,placeOf,linePt,loadProps,loadModels,MODEL,SCAN,clamp,lerp,smooth,rng} from './world.js';
import {live,twins,nightfall,Cloth,clothMat,flameMat,Water,Post,NOISE,MIRROR,mirrored} from './gfx.js';
import {CITY,dem,loadCity,loadPlace,buildCity,buildFar,rails} from './city.js';
import * as Shuk from './shuk.js';
import {Sim,turnTo,HANG} from './sim.js';
import {makeCat,loadCat,WIND,FUR} from './cat.js';
import {Dove} from './animals.js';
import {Pace,firstLevel} from './pace.js';
import {Tour} from './tour.js';
import {Lesson,MOVES} from './lesson.js';
import {Cape} from './cape.js';
import {loadPeople} from './people.js';
import {loadGazelles} from './gazelles.js';
import {MapView} from './mapview.js';
import {loadDogs} from './dogs.js';
import {loadBeasts} from './beasts.js';
import {loadLion} from './lions.js';
import {Pilot} from './pilot.js';
import {Roam,Free,follow} from './roam.js';
import {Swipe} from './swipe.js';
import {Tilt} from './tilt.js';
import {Gaze} from './gaze.js';
import {Antics} from './antics.js';
import {Evening} from './evening.js';
import {Sight,Flock,lighter,upload} from './scatter.js';
import {Lakes,streams,meadow} from './nature.js';
import {Population} from './life.js';
import * as S from './sound.js';
const {sin,cos,PI,abs,min,max,hypot,floor,round}=Math,$=s=>document.querySelector(s),el=(t,c,h)=>{const e=document.createElement(t);if(c)e.className=c;if(h!=null)e.innerHTML=h;return e};

// ---------- save ----------
const KEY='goldroofs.1';let save={done:{},mute:false};
try{save=Object.assign(save,JSON.parse(localStorage.getItem(KEY)||'{}'))}catch{}
if(save.ctl!==2){save.ctl=2;save.stick=true} // the joystick is the default, once also for those who played before
if(save.v!==3){if(Object.keys(save.done).length)save.old=save.done;save.done={};save.v=3} // the city moved to our own day: the seven places are new
const hot=window.claude?.hot;if(hot?.data?.save&&Object.keys(hot.data.save.done||{}).length>=Object.keys(save.done).length)save=hot.data.save;
const store=()=>{try{localStorage.setItem(KEY,JSON.stringify(save))}catch{const c=JSON.parse(JSON.stringify(save));for(const k in c.done)delete c.done[k].card;try{localStorage.setItem(KEY,JSON.stringify(c))}catch{}}};
hot?.snapshot?.(()=>({save:{...save,done:Object.fromEntries(Object.entries(save.done).map(([k,v])=>[k,{...v,card:undefined}]))}}));
const tour=new Tour(LEVELS,()=>save.done),bits=n=>[1,2,4].filter(b=>n&b).length;
const saved=()=>Object.values(save.done).reduce((s,d)=>s+bits(d.k),0);
S.init(save.mute);

// ---------- drawing ----------
const canvas=$('#c'),R=new T.WebGLRenderer({canvas,antialias:false,powerPreference:'high-performance'});
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;R.toneMapping=T.NoToneMapping;R.autoClear=false;
const post=new Post(R);let ratio=min(devicePixelRatio||1,1.75);const calm=matchMedia('(prefers-reduced-motion:reduce)').matches;
const cam=new T.PerspectiveCamera(56,1,.25,900),far=new T.PerspectiveCamera(56,1,8,16000);
const sceneA=new T.Scene,back=new T.Scene,mapS=new T.Scene;sceneA.fog=new T.Fog(0xffc791,12,2600);
const sun=new T.DirectionalLight(0xffe0b0,2.6),hemi=new T.HemisphereLight(0xc4cfe8,0xd0905c,.62);sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);Object.assign(sun.shadow.camera,{left:-27,right:27,top:27,bottom:-27,near:1,far:150});sun.shadow.bias=-.0004;sun.shadow.normalBias=.04;sun.shadow.radius=2.2;const lampL=[0,1].map(()=>{const l=new T.PointLight(0xff9a3c,0,11,1.7);sceneA.add(l);return l});sceneA.add(sun,sun.target,hemi);
for(const l of[sun,hemi,...lampL])l.layers.enable(MIRROR); // the same lights in the mirror and in the picture: another number of lights is another set of shaders
const bsun=new T.DirectionalLight(0xffe0b0,2.6),bhemi=new T.HemisphereLight(0xcfd4ec,0xd8a070,.7);back.fog=new T.Fog(0xffc791,12,2600);back.add(bsun,bsun.target,bhemi);
let tall=0,small=1,fov0=56;function size(){const w=innerWidth,h=innerHeight,a=w/h;tall=clamp((.85-a)/.35);R.setPixelRatio(min(ratio,Math.sqrt(2.6e6/(w*h))));R.setSize(w,h,false);post.size(R.domElement.width,R.domElement.height);fov0=clamp(2*Math.atan(.364/a)*180/PI,46,66);for(const c of[cam,far]){c.aspect=w/h;c.fov=fov0;c.updateProjectionMatrix()}}
addEventListener('resize',size);visualViewport?.addEventListener('resize',size);screen.orientation?.addEventListener?.('change',()=>setTimeout(size,120));new ResizeObserver(size).observe(document.documentElement);size();

// a real evening sky, photographed; it turns so that its sun stands in the west of Jerusalem
const SKY=[{n:'sky0',u:.5968,el:9.98,hz:[.325,.393,.414],k:1.5},{n:'sky1',u:.6383,el:7.25,hz:[.825,1.092,1.124],k:.72}],SK=[0,1,0,0,1,0,0,1,0,0,0],AZ=[258,266,250,262,254,256,262,250,258,262,256];
const loadSky=n=>{const q=SKY[n];return q.p||(q.p=new T.TextureLoader().loadAsync(`g/${q.n}.webp`).then(t=>{t.wrapS=T.RepeatWrapping;t.generateMipmaps=false;t.minFilter=T.LinearFilter;return q.t=t}))};
const skyU={m:{value:null},su:{value:0},sa:{value:0},k:{value:1},hz:{value:new T.Color},g:{value:new T.Color(0x6d6048)},env:{value:0},tn:{value:new T.Vector3(1,1,1)}};
const dome=new T.Mesh(new T.SphereGeometry(3000,48,32),new T.ShaderMaterial({uniforms:skyU,side:T.BackSide,depthWrite:false,depthTest:false,fog:false,vertexShader:'varying vec3 d;void main(){d=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
 fragmentShader:`varying vec3 d;uniform sampler2D m;uniform float su,sa,k,env;uniform vec3 hz,g,tn;void main(){vec3 v=normalize(d);float az=atan(v.x,-v.z),el=asin(clamp(v.y,-1.,1.))*57.29578;vec2 q=vec2(su+(az-sa)/6.2831853,1.-(90.-max(el,-2.))/93.516);vec3 p=pow(texture2D(m,q).rgb,vec3(2.2));vec3 c=min(p/max(vec3(1.)-p,vec3(.03)),vec3(14.))*k*tn;c=mix(c,hz,smoothstep(5.,.4,el)*.75);if(env>.5)c=mix(c,g,smoothstep(0.,-4.,el));gl_FragColor=vec4(c,1.);}`}));dome.scale.setScalar(4.6);dome.renderOrder=-9;dome.frustumCulled=false;back.add(dome);
const pmrem=new T.PMREMGenerator(R),envS=new T.Scene,envD=new T.Mesh(new T.SphereGeometry(40,48,32),dome.material);envS.add(envD);let envRT=null;
function relight(){skyU.env.value=1;envRT?.dispose();envRT=pmrem.fromScene(envS,.02,.1,100);skyU.env.value=0;for(const q of[sceneA,back,mapS])q.environment=envRT.texture;sceneA.environmentIntensity=1;back.environmentIntensity=1;mapS.environmentIntensity=.6}
const farU={uSat:{value:1},uWaveC:{value:new T.Vector3},uWaveR:{value:-99}},farM=materials(farU);
const C=h=>new T.Color(h);
function palette(n){const i=placeOf(n),night=LEVELS[n].night,q=SKY[SK[i]||0],a=AZ[i]*PI/180,e=q.el*PI/180;skyU.m.value=q.t;skyU.su.value=q.u;skyU.sa.value=a>PI?a-2*PI:a;skyU.k.value=q.k;skyU.tn.value.set(1,1,1);skyU.hz.value.setRGB(...q.hz).multiplyScalar(q.k).lerp(C(0xd9b592),.3);U.uSunW.value.set(sin(a)*cos(e),sin(e),-cos(a)*cos(e));U.uGlow.value.set(0xffb878).multiplyScalar(.8);
 const h=25*PI/180;palette.sun=new T.Vector3(sin(a)*cos(h),sin(h),-cos(a)*cos(h));for(const c of[sceneA,back])c.fog.color.copy(skyU.hz.value).multiplyScalar(.9);sun.color.set(0xffcf9c);sun.intensity=5.2;bsun.color.copy(sun.color);bsun.intensity=4.2;hemi.color.set(0xbfd0ee);hemi.groundColor.set(0xb89470);hemi.intensity=.35;bhemi.intensity=.35;
 // the last blue of the day, and a pale moon where the sun was
 if(night){skyU.tn.value.set(.055,.085,.17);skyU.hz.value.setRGB(.10,.125,.22);skyU.g.value.set(0x0b0d14);U.uGlow.value.set(0x3a2418);for(const c of[sceneA,back])c.fog.color.setRGB(.055,.07,.125);sun.color.set(0x9fb6ff);sun.intensity=.9;bsun.color.copy(sun.color);bsun.intensity=.7;hemi.color.set(0x7f9ae0);hemi.groundColor.set(0x3a3040);hemi.intensity=bhemi.intensity=.5}else skyU.g.value.set(0x6d6048);
 U.uLit.value=night?2.4:.9;relight()}

// ---------- pictures used in many places ----------
const dot=(()=>{const c=document.createElement('canvas');c.width=c.height=64;const g=c.getContext('2d'),r=g.createRadialGradient(32,32,0,32,32,32);r.addColorStop(0,'#fff');r.addColorStop(.25,'rgba(255,255,255,.75)');r.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=r;g.fillRect(0,0,64,64);return new T.CanvasTexture(c)})();
const heartT=(()=>{const c=document.createElement('canvas');c.width=c.height=64;const g=c.getContext('2d');g.fillStyle='#fff';g.beginPath();g.moveTo(32,54);g.bezierCurveTo(-8,26,14,2,32,20);g.bezierCurveTo(50,2,72,26,32,54);g.fill();return new T.CanvasTexture(c)})();
const glow=(col,s,o=1)=>{const q=new T.Sprite(new T.SpriteMaterial({map:dot,color:col,blending:T.AdditiveBlending,depthWrite:false,transparent:true,opacity:o,fog:false}));q.scale.setScalar(s);return q};
class Sparks{constructor(map,n){this.n=n;this.a=[];this.g=new T.BufferGeometry;this.g.setAttribute('position',new T.BufferAttribute(new Float32Array(n*3),3));this.g.setAttribute('color',new T.BufferAttribute(new Float32Array(n*4),4));this.g.setAttribute('sz',new T.BufferAttribute(new Float32Array(n),1));
  this.m=new T.Points(this.g,new T.ShaderMaterial({uniforms:{t:{value:map},k:{value:400}},transparent:true,depthWrite:false,vertexShader:'attribute vec4 color;attribute float sz;varying vec4 v;uniform float k;void main(){v=color;vec4 p=modelViewMatrix*vec4(position,1.);gl_PointSize=sz*k/-p.z;gl_Position=projectionMatrix*p;}',fragmentShader:'uniform sampler2D t;varying vec4 v;void main(){gl_FragColor=v*texture2D(t,gl_PointCoord);\n#include <colorspace_fragment>\n}'}));this.m.frustumCulled=false}
 // around a small cat (`k`) the sparks are small too, and as close to it
 add(x,y,z,n,col,o={}){const c=C(col),k=W?.k||1,h=sim?.p;if(k<1){if(hypot(x-h[0],y-h[1],z-h[2])<3){x=h[0]+(x-h[0])*k;y=h[1]+(y-h[1])*k;z=h[2]+(z-h[2])*k}o={...o,v:(o.v||2)*k,up:(o.up??2)*k,s:(o.s||.2)*k,r:(o.r||0)*k,h:(o.h||0)*k,g:(o.g??-3)*k}}for(let i=0;i<n;i++){const a=Math.random()*6.28,s=(o.v||2)*(.4+Math.random()*.6);this.a.push({p:[x+(o.r||0)*cos(a),y+Math.random()*(o.h||0),z+(o.r||0)*sin(a)],v:[cos(a)*s,(o.up??2)*(.5+Math.random()*.8),sin(a)*s],l:0,L:(o.L||.8)*(.7+Math.random()*.6),s:(o.s||.2)*(.6+Math.random()*.7),c,g:o.g??-3})}if(this.a.length>this.n)this.a.splice(0,this.a.length-this.n)}
 step(dt){const P=this.g.attributes.position,K=this.g.attributes.color,Z=this.g.attributes.sz;this.a=this.a.filter(q=>(q.l+=dt)<q.L);this.a.forEach((q,i)=>{for(let j=0;j<3;j++)q.p[j]+=q.v[j]*dt;q.v[1]+=q.g*dt;q.v[0]*=.98;q.v[2]*=.98;const f=1-q.l/q.L;P.setXYZ(i,...q.p);K.setXYZW(i,q.c.r,q.c.g,q.c.b,f);Z.setX(i,q.s*(.5+.5*f))});this.g.setDrawRange(0,this.a.length);P.needsUpdate=K.needsUpdate=Z.needsUpdate=true;this.m.material.uniforms.k.value=R.domElement.height*.9}}
const dust=new Sparks(dot,260),hearts=new Sparks(heartT,40);sceneA.add(dust.m,hearts.m);

let pomGeo,farPom,cat,cape,dove;const sight=new Sight; // what the camera sees now
const blob=new T.Mesh(new T.PlaneGeometry(1.5,1.5).rotateX(-PI/2),new T.MeshBasicMaterial({map:dot,color:0x1a100c,transparent:true,opacity:.28,depthWrite:false,fog:false,polygonOffset:true,polygonOffsetFactor:-2}));sceneA.add(blob);

// ---------- a neighbourhood ----------
let W=null,sim=null,state='title',lev=0,view={yaw:0,pos:new T.Vector3,look:new T.Vector3,y:0},input={x:0,z:0,jump:false},time=0,noShadow=[];
function clear(){if(!W)return;sceneA.remove(W.g);W.g.traverse(o=>o.isInstancedMesh?o.dispose():o.skeleton?.dispose());W.g.traverse(o=>{if(o.geometry&&!o.geometry.keep&&!o.isSkinnedMesh)o.geometry.dispose()});back.remove(W.back);W.back?.traverse(o=>{if(o.geometry&&!o.geometry.keep)o.geometry.dispose()});W=null}
function posts(b,x,z,y,gy,w,l,yaw,H=3){const c=cos(yaw),s=sin(yaw);for(const i of[-1,1])for(const j of[-1,1]){const X=i*w/2,Z=j*l/2;b.add(box(0,0,0,.13,H+.16,.13,0xa87c52,5),x+X*c+Z*s,y-H,z-X*s+Z*c,yaw)}for(const j of[-1,1])b.add(box(0,-.05,j*l/2,w+.3,.1,.1,0xb08658,5),x,y,z,yaw)}
const lathe=(pts,seg=22)=>new T.LatheGeometry(pts.map(([a,b])=>new T.Vector2(a,b)),seg),mat4=(x,y,z,s=1,ry=0,rx=0)=>new T.Matrix4().compose(new T.Vector3(x,y,z),new T.Quaternion().setFromEuler(new T.Euler(rx,ry,0,'YXZ')),new T.Vector3(s,s,s));
const clothes=[[0xf0e2c6,0x9a3b34],[0xd8c39c,0x4d6b7c],[0x9d2f36,0xe8d3a4],[0xc89a55,0x7a4a2c],[0x7e8a5c,0xe9dcb8],[0xf4ead6,0xc08a4a]];
function rope(l,dip,at){const a=[];for(let k=0;k<=30;k++){const e=.9/l.len,t=-e+k/30*(1+2*e),q=linePt(l,t);q[1]+=HANG+dip*(1-max(0,1-abs(t-at)*l.len/6)**1.4)*clamp(5*min(t,1-t));a.push(q)}return a}
function load(i){
 clear();lev=i;const L=plan(i),g=new T.Group,D=LEVELS[i];W={L,g,stones:[],hearts:3,flow:0,lamps:[],kits:[],jars:[],cloths:[],lit:0,got:0,poms:0,kmask:0,sat:.82,follow:[],hist:[],secret:false,modern:D.modern};const free=!!D.roam;sim=free?new Roam(L):new Sim(L);W.pilot=free?new Free(view):new Pilot(sim);W.free=free;W.k=D.small||1;cat.g.scale.setScalar(W.k);dove.body.g.scale.setScalar(W.k<1?.3:.62);cam.near=W.k<1?.07:.25;cam.updateProjectionMatrix();post.oc.uniforms.reach.value=W.k;shade();sides();
 const lastR=L.route[L.route.length-1],mid=L.route[floor(L.route.length/2)],a0=L.route[L.route.length-4],dx=lastR[0]-a0[0],dz=lastR[2]-a0[2],yaw=Math.atan2(-dx,-dz);W.tdir=yaw;
 const night=!!D.night;W.night=night;nightfall(night,sceneA,back);palette(i);W.sunDir=palette.sun;bsun.position.copy(W.sunDir).multiplyScalar(100);
 const D0=CITY.lv[L.lv];g.add(mirrored(buildCity(L,D0,parts,Bins,Shuk,L.lv,MODEL)));for(const b of L.chunks)if(b)g.add(mirrored(b.mesh(M,true)));g.add(...L.scatter.build(M));rails(g,L,D0);if(L.waters.length)W.water=new Lakes(L.waters,g,sceneA.fog.color);if(D.skin||D0.garden){W.meadow=meadow(L,{lines:D0.paths,mown:!!D.dogs,within:D0.garden},L.way);g.add(...W.meadow.meshes)}if(D.skin)g.add(streams(D0.streams,L.ground));W.back=buildFar(L,D0,Bins,L.lv);W.sails=W.back.getObjectByName('sails');back.add(W.back);
 const stat=new Bins;
 for(const f of L.fx){
  if(f.t==='awn'){const p=f.p,w=5.2,l=p.hz*2,c=cos(p.yaw),s=sin(p.yaw);f.c=new Cloth(12,9,(u,v)=>{const X=(u-.5)*w,Z=(v-.5)*l;return[p.x+X*c+Z*s,p.y+.16-.22*(1-(2*v-1)**2),p.z-X*s+Z*c]},(a,b)=>b===0||b===9,clothMat(f.col,0xf3e4c2,9),{stiff:6,wind:.5});g.add(f.c.m);W.cloths.push([f.c,p.x,p.z]);posts(stat,p.x,p.z,p.y+.14,0,w,l,p.yaw,7);f.k=0}
  else if(f.t==='slide'){const p=f.p,w=4.2,c=cos(p.yaw),s=sin(p.yaw);f.c=new Cloth(8,14,(u,v)=>{const X=(u-.5)*w,Z=(v-.5)*f.len;return[p.x+X*c+Z*s,p.y+p.slope*Z+.05-.16*(1-(2*u-1)**2),p.z-X*s+Z*c]},(a,b)=>a===0||a===8||b===0||b===14,clothMat(f.col,0xf3e4c2,7),{stiff:6,wind:.35});g.add(f.c.m);W.cloths.push([f.c,p.x,p.z]);for(const j of[-1,0,1])for(const k of[-1,1]){const X=k*w/2,Z=j*f.len*.48,y=p.y+p.slope*Z;stat.add(box(0,-7,0,.13,7.12,.13,0xa87c52,5),p.x+X*c+Z*s,y,p.z-X*s+Z*c,p.yaw)}const R=hypot(f.len,f.drop),an=Math.atan2(f.drop,f.len);for(const k of[-1,1])stat.geo(new T.CylinderGeometry(.055,.06,R+.3,8),new T.Matrix4().makeTranslation(p.x+k*w/2*c,p.y+.03,p.z-k*w/2*s).multiply(new T.Matrix4().makeRotationY(p.yaw)).multiply(new T.Matrix4().makeRotationX(PI/2-an)),0xb08658,'wood')}
  else if(f.t==='line'){const l=f.l;f.pts=rope(l,0,0);f.geo=()=>new T.TubeGeometry(new T.CatmullRomCurve3(f.pts.map(q=>new T.Vector3(q[0],q[1]-.03,q[2]))),44,.032,6);const rg=f.geo();rg.setAttribute('color',new T.Float32BufferAttribute(new Float32Array(rg.attributes.position.count*3).map((_,k)=>[.72,.58,.38][k%3]),3));f.m=new T.Mesh(rg,M.linen);f.m.castShadow=true;f.m.frustumCulled=false;g.add(f.m);
   const r=rng(l.seed*999|0),ux=(l.b[0]-l.a[0])/l.len,uz=(l.b[2]-l.a[2])/l.len,ang=Math.atan2(-ux,-uz),side=(q,w,h=0)=>[q[0]-uz*w,q[1]+h,q[2]+ux*w];
   // a wooden frame at each end carries the rope
   for(const e of[-.9/l.len,1+.9/l.len]){const q=linePt(l,e),fl=e<0?l.a[1]-.3:l.b[1]-.5,top=q[1]+HANG+.12;for(const w of[-2.7,2.7]){const c=side(q,w);stat.geo(new T.CylinderGeometry(.085,.11,top-fl+.3,10),mat4(c[0],(top+fl)/2,c[2]),0xa87c52,'wood')}const m=new T.Matrix4().makeRotationY(ang).multiply(new T.Matrix4().makeRotationZ(PI/2)).setPosition(q[0],top,q[2]);stat.geo(new T.CylinderGeometry(.1,.1,5.9,10),m,0x9a7048,'wood');stat.geo(new T.TorusGeometry(.1,.035,8,14),new T.Matrix4().makeRotationY(ang+PI/2).setPosition(q[0],top-.03,q[2]),0xc8a878,'linen')}
   // the washing hangs on two lines beside the ride
   for(const w of[-3.4,3.4]){const at=t=>side(linePt(l,t),w,1.75+l.sag*2.2*t*(1-t));stat.geo(new T.TubeGeometry(new T.CatmullRomCurve3([...Array(13)].map((_,k)=>V.set(...at(k/12)).clone())),36,.022,5),new T.Matrix4(),0xb89468,'linen');for(const e of[0,1]){const q=at(e);stat.geo(new T.CylinderGeometry(.06,.08,2.6,8),mat4(q[0],q[1]-1.2,q[2]),0xa87c52,'wood')}
    for(let k=.1+r()*.08;k<.9;k+=.17+r()*.13){const cw=1.1+r()*.9,h=1+r()*1,t0=k,c=new Cloth(6,7,(u,v)=>{const q=at(t0+(u-.5)*cw/l.len);return[q[0],q[1]-.03-v*h,q[2]]},(a,b)=>b===0,clothMat(...clothes[floor(r()*6)]),{stiff:4,wind:1.25});g.add(c.m);const q=at(t0);W.cloths.push([c,q[0],q[2],140])}}
   // the basket itself, hung from a wheel; its origin is the point on the rope
   const b=new Bins,R=.66;b.scan('basket',0,-HANG-.07,0,PI/2,3.7,0xffffff,0,1.2);b.geo(new T.TorusGeometry(R,.075,10,30),new T.Matrix4().makeScale(.82,1,1.06).multiply(new T.Matrix4().makeRotationX(PI/2)).setPosition(0,-HANG+.45,0),0xc22d2a,'linen');
   for(let k=0;k<4;k++){const a=PI/4+k*PI/2,A=new T.Vector3(cos(a)*R*.82,-HANG+.45,sin(a)*R*1.06),B2=new T.Vector3(cos(a)*.05,-.42,sin(a)*.05);b.geo(new T.TubeGeometry(new T.LineCurve3(A,B2),1,.026,6),new T.Matrix4(),0xc8a470,'linen');b.geo(new T.SphereGeometry(.075,10,8),new T.Matrix4().setPosition(A),0xc8a470,'linen')}
   b.geo(new T.BoxGeometry(.1,.5,.17),new T.Matrix4().setPosition(-.09,-.2,0),0x8f6640,'wood');b.geo(new T.BoxGeometry(.1,.5,.17),new T.Matrix4().setPosition(.09,-.2,0),0x8f6640,'wood');
   f.b=new T.Group;f.b.rotation.order='YXZ';f.b.rotation.y=ang;f.b.add(b.mesh());const wb=new Bins;wb.geo(new T.CylinderGeometry(.17,.17,.07,18),new T.Matrix4().makeRotationZ(PI/2),0xc09a66,'wood');wb.geo(new T.BoxGeometry(.09,.3,.05),new T.Matrix4(),0x6e4a2c,'wood');f.wh=wb.mesh();f.b.add(f.wh);g.add(f.b);f.pv=0;f.pt=0}
  else if(f.t==='stone'){const b=new Bins,sc=[['r0',.72,.42],['r2',.74,.3],['r0',.7,.4]][f.p.i%3];b.scan(sc[0],0,0,0,0,sc[1],0xf2e0c0,0,sc[2]);const gm=b.g.rock.p;let top=-9;for(let k=1;k<gm.length;k+=3)if(hypot(gm[k-1],gm[k+1])<1)top=max(top,gm[k]);f.off=-top+.06;const m=f.m=new T.Group;m.add(new T.Object3D);m.children[0].rotation.y=f.p.i*1.9;m.position.set(f.p.x,f.p.y+f.off,f.p.z);(W.stones[f.p.i%3]||=new Flock(b.mesh().children.map(q=>[q.geometry,q.material]),{castShadow:true,receiveShadow:true})).add(m);f.k=0}
  else if(f.t==='ring'){const m=f.m=new T.Group;const b=new Bins;b.geo(new T.TorusGeometry(2,.07,12,64),new T.Matrix4(),0xffc861,'gold');const fe=[];for(let k=0;k<26;k++){const a=k*PI/13,c=[cos(a)*2,sin(a)*2,0];fe.push([k,a])}m.add(b.mesh());for(const[k,a]of fe){const q=new T.Mesh(W.lf||(W.lf=(()=>{const q=new T.PlaneGeometry(.32,.7);q.translate(0,.3,0);return q})()),W.lm||(W.lm=(()=>{const t=new T.TextureLoader().load('ui/feathers.webp');t.colorSpace=T.SRGBColorSpace;t.repeat.set(.24,.49);t.offset.set(.005,.505);return new T.MeshStandardMaterial({map:t,alphaTest:.4,side:T.DoubleSide,color:0xfff4dc,emissive:0xffb24a,emissiveIntensity:.35,roughness:.8})})()));q.position.set(cos(a)*2,sin(a)*2,0);q.rotation.set(0,0,a-PI/2+(k%2?.5:-.5));q.rotateX(k%2?.35:-.35);m.add(q)}m.add(glow(0xffa838,6.4,.3));m.position.set(f.x,f.y,f.z);m.rotation.y=f.yaw;g.add(m);f.k=0}
  else if(f.t==='wind'){f.k=0}
  else if(f.t==='car'){f.m=carMesh(f.car.hz*2,f.nose,f.car.bins);g.add(f.m)}
  else if(f.t==='hall'){for(let k=0;k<2;k++){const q=glow(0xffb45a,7,.3),z=(k-.5)*f.len*.5;q.position.set(f.x+z*sin(f.yaw),f.y,f.z+z*cos(f.yaw));g.add(q)}}
  else if(f.t==='pic'){const m=new T.Mesh(new T.PlaneGeometry(f.w,f.h),live(new T.MeshStandardMaterial({map:picture(f.kind),roughness:.62}),'plain'));m.position.set(f.x,f.y,f.z);m.rotation.y=f.yaw;m.receiveShadow=true;g.add(m)}
  else if(f.t==='home'){f.m=glow(0xffb040,9,.22);f.m.position.set(f.x,f.y+1.6,f.z);g.add(f.m);W.home=f}
  else if(f.t==='jar'){const b=new Bins;b.model(['chair','gas','crate'][f.i%3],0,0,0,f.i*2.3,1.1);f.m=b.mesh();f.m.position.set(f.x,f.y,f.z);g.add(f.m);f.ax=f.az=0;f.wx=f.wz=0;W.jars.push(f)}
 }
 for(const q of W.stones)if(q)g.add(...q.meshes.map(mirrored));
 const winds=L.fx.filter(f=>f.t==='wind');W.winds=winds;
 const poms=L.items.filter(o=>o.t==='pom');W.pomTotal=poms.length;W.pm=new T.InstancedMesh(pomGeo,M.fruit,poms.length);W.pm.frustumCulled=false;W.pm.castShadow=true;W.pf=new T.InstancedMesh(farPom||=lighter(pomGeo,9),M.fruit,poms.length);W.pf.frustumCulled=false;W.pf.castShadow=true;poms.forEach((o,k)=>o.k=k);W.pl=poms;g.add(W.pm,W.pf);
 // loose fruit that rolls when it is touched
 W.balls=[];for(const p of L.plats)if(p.kind==='roof'&&!p.side&&W.balls.length<26&&rng(p.x*9|0)()<.55){const r=rng(p.z*7|0);for(let k=0;k<3;k++){const lx=(r()-.5)*p.hx*1.5,lz=(r()-.5)*p.hz*1.4;W.balls.push({p:[p.x+lx*p.c+lz*p.s,p.y+.13,p.z-lx*p.s+lz*p.c],v:[0,0,0],q:new T.Quaternion(r(),r(),r(),1).normalize(),on:p,r:.13})}}
 W.bm=new T.InstancedMesh(SCAN.apple,M.fruit,max(1,W.balls.length));W.bm.count=W.balls.length;W.bm.castShadow=W.bm.receiveShadow=true;W.bm.frustumCulled=false;g.add(W.bm);
 let kn=0;const FA=[],FU=[];for(const o of L.items){
  if(o.t==='lamp'){lantern(stat,o.x,o.y,o.z);o.fx=o.x;o.fz=o.z;o.fy=o.y+1.42;o.fi=FA.length/24;for(const[u,v]of[[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]){FA.push(o.fx,o.fy,o.fz,-1);FU.push(u,v)}o.h=glow(0xff9a30,3.4,0);o.h.position.set(o.fx,o.fy+.18,o.fz);g.add(o.h);W.lamps.push(o)}
  if(o.t==='kit'){o.i=kn;o.beam=glow(0xffe2a0,2.6*W.k,.25);o.beam.position.set(o.x,o.y+.5*W.k,o.z);g.add(o.beam);kn++;W.kits.push(o)}
  if(o.t==='secret'){const b=new Bins,q=pomGeo.clone();b.geo(q,new T.Matrix4(),0xffcf6a,'gold');o.m=b.mesh();o.m.scale.setScalar(6*W.k);o.m.position.set(o.x,o.y,o.z);o.gl=glow(0xffb63a,3*W.k,.45);o.gl.position.copy(o.m.position);g.add(o.m,o.gl)}
 }
 {const q=W.fg=new T.BufferGeometry;q.setAttribute('at',new T.Float32BufferAttribute(FA,4));q.setAttribute('uv',new T.Float32BufferAttribute(FU,2));q.setAttribute('position',new T.Float32BufferAttribute(new Float32Array(FA.length/4*3),3));const f=new T.Mesh(q,flameMat);f.frustumCulled=false;g.add(f);W.fm=f}
 g.add(stat.mesh());W.antics=new Antics(L,g,lev*17+3);if(night)W.evening=new Evening(L,g,7);sceneA.add(g);life(yaw);
 const q=L.plats[0];cat.g.visible=dove.body.g.visible=true;view.yaw=q.yaw;view.y=0;U.uWaveR.value=-99;U.uSat.value=W.sat;place(0,true);dove.pos.set(q.x,q.y+4,q.z);
 S.air({birds:D.water?.1:.2,wind:D.skin?.14:.09,water:D.water?.3:0});hud();
}
const V=new T.Vector3,Mx=new T.Matrix4,Q=new T.Quaternion,E3=new T.Euler,V1=new T.Vector3;

// ---------- small life: motes in the light, smoke from ovens, pigeons on the roofs, swifts in the sky ----------
const motes=(()=>{const n=130,p=[];for(let i=0;i<n;i++)p.push(Math.random(),Math.random(),Math.random());const g=new T.BufferGeometry;g.setAttribute('position',new T.Float32BufferAttribute(p,3));const m=new T.Points(g,new T.ShaderMaterial({uniforms:{uTime:U.uTime,c:{value:new T.Vector3},col:{value:new T.Color(0xffd9a0)},s:U.uSunW,k:{value:800}},transparent:true,depthWrite:false,blending:T.AdditiveBlending,vertexShader:`uniform float uTime,k;uniform vec3 c,s;varying float a;void main(){vec3 b=vec3(22.,11.,22.),p=position*b+vec3(uTime*.5+sin(uTime*.6+position.y*40.)*.7,sin(uTime*.4+position.x*50.)*.8,uTime*.32);p=mod(p-c,b)-b*.5;vec3 w=p+c;vec4 v=viewMatrix*vec4(w,1.);float d=-v.z;a=smoothstep(.6,2.5,d)*smoothstep(13.,6.,d)*(.35+.9*pow(max(dot(normalize(w-cameraPosition),normalize(s)),0.),2.))*(.55+.45*sin(uTime*2.+position.z*60.));gl_PointSize=k*.035/d;gl_Position=projectionMatrix*v;}`,fragmentShader:'uniform vec3 col;varying float a;void main(){float r=length(gl_PointCoord-.5);gl_FragColor=vec4(col*a*smoothstep(.5,.1,r)*.8,1.);}'}));m.frustumCulled=false;sceneA.add(m);return m})();
const wisps=(()=>{const n=6,m=26,a=[],b=[];for(let i=0;i<n;i++)for(let j=0;j<m;j++){a.push(i,j/m,Math.random());b.push(0,0,0)}const g=new T.BufferGeometry;g.setAttribute('a',new T.Float32BufferAttribute(a,3));g.setAttribute('position',new T.Float32BufferAttribute(b,3));const q=new T.Points(g,new T.ShaderMaterial({uniforms:{uTime:U.uTime,o:{value:Array.from({length:n},()=>new T.Vector4(0,-999,0,1))},k:{value:800},col:{value:new T.Color}},transparent:true,depthWrite:false,vertexShader:`attribute vec3 a;uniform vec4 o[6];uniform float uTime,k;varying float f;void main(){vec4 b=o[int(a.x+.5)];float t=fract(a.y+uTime*.045);vec3 p=b.xyz+vec3(t*t*9.+sin(t*9.+a.x)*.8*t,t*17.,t*t*5.+cos(t*7.+a.z*3.)*.6*t);vec4 v=viewMatrix*vec4(p,1.);f=smoothstep(0.,.1,t)*pow(1.-t,1.4)*.2;gl_PointSize=min(k*(.7+t*4.6)/-v.z,220.);gl_Position=projectionMatrix*v;}`,fragmentShader:'uniform vec3 col;varying float f;void main(){float r=length(gl_PointCoord-.5);gl_FragColor=vec4(col,f*smoothstep(.5,.05,r));}'}));q.frustumCulled=false;sceneA.add(q);return q})();
// a wind spiral of dust and feathers
const gusts=(()=>{const n=240,a=[];for(let i=0;i<n;i++)a.push(i/n,Math.random(),Math.random());const g=new T.BufferGeometry;g.setAttribute('position',new T.Float32BufferAttribute(a,3));const q=new T.Points(g,new T.ShaderMaterial({uniforms:{uTime:U.uTime,o:{value:new T.Vector3(0,-999,0)},k:{value:800}},transparent:true,depthWrite:false,blending:T.AdditiveBlending,vertexShader:'uniform vec3 o;uniform float uTime,k;varying float f;void main(){float t=fract(position.x*7.+uTime*(.24+position.y*.12)),a=position.x*40.+t*13.+uTime*1.2,r=1.1+t*1.2+position.z*.5;vec3 p=o+vec3(cos(a)*r,t*13.,sin(a)*r);vec4 v=viewMatrix*vec4(p,1.);f=smoothstep(0.,.12,t)*smoothstep(1.,.7,t);gl_PointSize=k*(.05+position.y*.07)/-v.z;gl_Position=projectionMatrix*v;}',fragmentShader:'varying float f;void main(){float r=length(gl_PointCoord-.5);gl_FragColor=vec4(vec3(1.,.78,.42)*f*smoothstep(.5,.0,r),1.);}'}));q.frustumCulled=false;sceneA.add(q);return q})();
function life(yaw){const L=W.L;W.npc=new Population(L,W.g,lev*31+5);W.kits.forEach(o=>o.npc=W.npc.kitten(o,[1,2,3,4,0][(lev*3+o.i)%5]));W.world={hero:sim,view,trail:W.hist,goal:L.goal,lead:L.route[1],emit:npcEvent};
 const o=wisps.material.uniforms.o.value;o.forEach((v,k)=>{const q=L.route[floor((k+.5)/6*L.route.length)],s=k%2?1:-1;v.set(q[0]+cos(yaw)*s*(24+k*3),q[1]-4,q[2]-sin(yaw)*s*(24+k*3),1)});wisps.material.uniforms.col.value.copy(sceneA.fog.color).lerp(C(0xffffff),.35)}
// what the living things do to the ears and the eyes of the player
function npcEvent(e,n){const q=n.pos;if(e==='flutter'||e==='stampede')S.flutter();if(e==='bark')S.bark(.06);if(e==='call')S.meow(1.75,.02+.07*(1-n.near/26));if(e==='spotted'&&n.friendly){hearts.add(q.x,q.y+2,q.z,2,0xffc62e,{v:.5,up:1.2,s:.24,L:.9,g:-.4})}if(e==='greet'){S.meow(n.voice,.06);hearts.add(q.x,q.y+.9,q.z,4,0xff6a72,{v:.8,up:1.6,s:.32,L:1,g:-.6});if(!n.met){n.met=1;flow(2)}}}
function creatures(dt,t){const p=sim.p;

 // fruit: rolls, bounces, falls over the edge
 W.balls.forEach((b,i)=>{const q=b.p,v=b.v;const dx=q[0]-p[0],dz=q[2]-p[2],d=hypot(dx,dz);if(d<.52&&abs(q[1]-p[1]-.2)<.5){const s=hypot(sim.v[0],sim.v[2]);v[0]=dx/d*(1.2+s*.75)+sim.v[0]*.25;v[2]=dz/d*(1.2+s*.75)+sim.v[2]*.25;v[1]=.8+s*.18;S.tok(.05)}
  if(v[0]||v[1]||v[2]||b.fall){v[1]-=16*dt;q[0]+=v[0]*dt;q[1]+=v[1]*dt;q[2]+=v[2]*dt;const o=b.on,X=q[0]-o.x,Z=q[2]-o.z,lx=X*o.c-Z*o.s,lz=X*o.s+Z*o.c;b.fall=abs(lx)>o.hx||abs(lz)>o.hz;if(!b.fall&&q[1]<o.y+b.r&&q[1]>o.y-.4){q[1]=o.y+b.r;v[1]=v[1]<-1.2?-v[1]*.38:0;v[0]*=1-dt*1.3;v[2]*=1-dt*1.3;if(hypot(v[0],v[2])<.05&&!v[1])v[0]=v[2]=0}const s=hypot(v[0],v[2]);if(s>.02)b.q.premultiply(Q.setFromAxisAngle(V.set(v[2]/s,0,-v[0]/s),s*dt/b.r))}
  W.bm.setMatrixAt(i,Mx.compose(V.set(q[0],q[1]-b.r,q[2]),Q.identity(),V1.setScalar(1)).multiply(new T.Matrix4().makeTranslation(0,b.r,0)).multiply(new T.Matrix4().makeRotationFromQuaternion(b.q)).multiply(new T.Matrix4().makeTranslation(0,-b.r,0)).scale(V1.setScalar(2.9)))});W.bm.instanceMatrix.needsUpdate=true;
 // jars rock on their foot
 for(const j of W.jars){if(!j.wx&&!j.wz&&!j.ax&&!j.az)continue;const e=v=>-Math.sign(v)*6-v*30;j.wx+=e(j.ax)*dt*(j.ax?1:0);j.wz+=e(j.az)*dt*(j.az?1:0);j.wx*=1-dt*2.4;j.wz*=1-dt*2.4;const a=j.ax,b=j.az;j.ax=clamp(j.ax+j.wx*dt,-.42,.42);j.az=clamp(j.az+j.wz*dt,-.42,.42);if(a*j.ax<0){j.wx*=.62;S.clay(min(.05,abs(j.wx)*.03))}if(b*j.az<0)j.wz*=.62;if(abs(j.ax)+abs(j.az)<.012&&abs(j.wx)+abs(j.wz)<.12)j.ax=j.az=j.wx=j.wz=0;const l=hypot(j.ax,j.az);j.m.rotation.set(j.az,0,-j.ax);j.m.position.y=j.y+sin(l)*.2}}

// ---------- camera: always behind, turning by itself along the path ----------
// now and then, as a glide begins, a short look at the flying cat from the side; the way ahead stays in the picture
const PEEK={angle:.66,long:.8,rest:16};
function peek(){if(calm||lesson.left.length||time-(W.peeked??-1e9)<PEEK.rest)return;W.peeked=time;view.peek=0;view.from=W.pilot.lane>.5?-1:W.pilot.lane<-.5?1:-(view.from||1)}
function aside(dt,p){view.peek=(view.peek??9)+dt;const on=view.peek<PEEK.long&&sim.gliding?1:0,k=min(1,dt*6);view.pa=lerp(view.pa||0,on,k);view.pb=lerp(view.pb||0,view.pa,k);const b=view.pb;if(b<.002)return;
 const a=view.yaw+view.from*PEEK.angle*b,d=view.D*(1-.36*b);V.set(p[0]+sin(a)*d,view.pos.y-b*2.3,p[2]+cos(a)*d);view.pos.lerp(V,min(1,b*3));V.set(p[0]-sin(view.yaw)*2.6,p[1]+.7,p[2]-cos(view.yaw)*2.6);view.look.lerp(V,b)}
function place(dt,snap){
 if(W.free){follow(view,sim,dt,snap,tall,W.k);view.side=view.quick=0;view.kick=(view.kick||0)*Math.exp(-dt*9);cam.position.copy(view.pos);cam.position.y-=view.kick*W.k;cam.lookAt(view.look);if(abs(cam.fov-fov0)>.02)for(const q of[cam,far]){q.fov=fov0;q.updateProjectionMatrix()}return}
 const p=sim.p,a=sim.along(sim.s-1.5),b=sim.along(sim.s+11),want=Math.atan2(a[0]-b[0],a[2]-b[2]);view.yv=snap?0:lerp(view.yv||0,clamp(((want-view.yaw+PI*5)%(2*PI)-PI)*1.9,-1.3,1.3),min(1,dt*3.5));view.yaw=snap?want:view.yaw+view.yv*dt;
 const air=sim.st==='air'&&!sim.climbing&&!sim.gliding,ty=air&&p[1]>sim.groundY-1&&p[1]<sim.groundY+3.4?sim.groundY+(p[1]-sim.groundY)*.35:p[1];view.y=snap?ty:lerp(view.y,ty,min(1,dt*(p[1]<sim.groundY-1?6:3.6)));
 const D=lerp(9.8,12,tall)+(sim.boost>0?.9:0)+(sim.go||0)*.75+(sim.gliding?.8:0);view.D=lerp(view.D||D,D,min(1,dt*2));const s=sin(view.yaw),c=cos(view.yaw);
 view.up=snap?0:lerp(view.up||0,sim.st==='line'?1.7:0,min(1,dt*2.6));
 // the picture follows the way more than the cat: a stroke to the side is seen as a move to that side
 const lane=W.pilot.side,quickly=snap?1:1-Math.exp(-dt*22),slowly=snap?1:1-Math.exp(-dt*5);view.off=lerp(view.off||0,lane?.off||0,quickly);view.mid=lerp(view.mid||0,view.off*.38,slowly);if(lane){view.rx=lane.x;view.rz=lane.z}const shift=clamp(view.off-view.mid,-2.6,2.6);view.sx=lerp(view.sx||0,shift*(view.rx||0),quickly);view.sz=lerp(view.sz||0,shift*(view.rz||0),quickly);const px=p[0]-view.sx,pz=p[2]-view.sz;
 view.pos.set(px+s*view.D,view.y+lerp(4.3,5.9,tall)+view.up,pz+c*view.D);view.look.set(px-s*5,view.y+lerp(1.2,1.4,tall),pz-c*5);
 aside(snap?1:dt,p);
 const k=snap?1:min(1,dt*4),side=clamp((sim.v[0]*c-sim.v[2]*s)/9,-1,1),quick=sim.boost>0?1:(sim.go||0)*.45;view.side=lerp(view.side||0,side,k);view.quick=lerp(view.quick||0,quick,k);view.kick=(view.kick||0)*Math.exp(-dt*9);
 cam.position.copy(view.pos);cam.position.y-=view.kick;cam.lookAt(view.look);if(!calm)cam.rotateZ(-(view.side*.014)-(view.yv||0)*.035);
 const fov=fov0*(calm?1:1+.09*view.quick);if(abs(cam.fov-fov)>.02)for(const q of[cam,far]){q.fov=fov;q.updateProjectionMatrix()}}
// a streak: every fruit, light and leap in a row counts, and a long one makes each fruit worth more
const worth=()=>W.flow>=25?3:W.flow>=10?2:1,buzz=n=>{if(!calm)navigator.vibrate?.(n)};
function flow(n){const o=worth();W.flow=(W.flow||0)+n;W.fl=2.6;const w=worth();if(w>o){say(w===2?'רצף! כל רימון שווה 2':'רצף מטורף! כל רימון שווה 3',1500);S.chord();buzz(18);hearts.add(sim.p[0],sim.p[1]+1,sim.p[2],9,0xffc62e,{v:2.2,up:2.8,s:.3,L:.9,g:-3})}}
function streak(dt){const f=$('#flow');if(sim.st!=='carry'&&sim.st!=='line'&&!sim.car?.train.solo)W.fl=(W.fl||0)-dt;if(W.fl<=0)W.flow=0;const on=W.flow>=4;f.classList.toggle('on',on);S.lift(clamp(W.flow/25,0,1));if(!on)return;f.style.setProperty('--k',clamp(W.fl/2.6,0,1));f.classList.toggle('hot',W.flow>=10);if(f.n!==W.flow){f.n=W.flow;$('#fN').textContent=W.flow;$('#fX').textContent=worth()>1?'×'+worth():'';if(!calm)f.firstElementChild.animate([{transform:'scale(1.25)'},{transform:'scale(1)'}],220)}}

// ---------- one step of play ----------
const lesson=new Lesson($('#lesson'),()=>{save.taught=2;if(save.stick)save.taughtStick=1;if(save.tilt)save.taughtTilt=1;store()});
const say=(t,ms=1600)=>{const b=$('#say');b.textContent=t;b.classList.add('on');clearTimeout(say.t);say.t=setTimeout(()=>b.classList.remove('on'),ms)};
function hud(){if(!W)return;$('#hh').innerHTML=[0,1,2].map(i=>`<svg class="${i<W.hearts?'on':''}" viewBox="0 0 32 30"><path d="M16 28C-6 13 5-3 16 7 27-3 38 13 16 28z"/></svg>`).join('');$('#hh').setAttribute('aria-label',`${W.hearts} לבבות`);$('#hk').innerHTML=W.kits.map(k=>`<i class="${k.got?'on':''}">${CATICON}</i>`).join('');pop('#hl',W.lit+'/'+W.lamps.length);pop('#hp',''+W.poms)}
const CATICON=$('#wC').innerHTML;
const pop=(id,v)=>{const e=$(id);if(e.dataset.v===v)return;const old=e.dataset.v;e.dataset.v=v;e.textContent=v;if(old!==undefined&&!calm)e.closest('.pill')?.animate([{transform:'scale(1)'},{transform:'scale(1.22) rotate(-4deg)'},{transform:'scale(1)'}],{duration:320,easing:'cubic-bezier(.3,1.8,.5,1)'})};
// ---------- steering: the cat runs by itself, unless the player chose the joystick ----------
const stick={x:0,z:0}; // the thumb's movement, smoothed
const hand={press:false,hop:0,up:false,dive:false}; // strokes: a hop lasts long enough for a full jump, and longer while the finger stays
// every jump, by finger, key or button, is asked for once, so even the shortest press between two pictures counts
const tilt=new Tilt;
const press=()=>{hand.press=true;hand.hop=.4},pressed=()=>{const p=hand.press;hand.press=false;return p};
function steer(dt){
 if(W.free){const k=1-Math.exp(-dt*11);stick.x+=(input.x-stick.x)*k;stick.z+=(input.z-stick.z)*k;return{...W.pilot.steer(soft(stick.x),soft(stick.z)),jump:input.jump,press:pressed()}}
 if(save.stick&&input.z<-.2)lesson.did('side'); // the first push ahead: understood
 if(save.tilt&&tilt.on){const side=clamp(tilt.step(dt)+input.x,-1,1);if(abs(side)>.3)lesson.did('side');return{auto:true,hand:true,...W.pilot.steer(dt,false,{side,place:true,ahead:hand.rest||input.z>.5?0:1}),jump:input.jump,press:pressed()}}
 if(!save.stick){const g=W.gp?Math.round(input.x):0;if(g&&g!==W.gx)W.pilot.step(g);W.gx=g;hand.hop-=dt;const air=sim.st==='air';if(!air)hand.dive=false;
  return{auto:true,...W.pilot.steer(dt,input.z>.5),jump:input.jump||hand.up||hand.hop>0,dive:air&&(hand.dive||input.z>.5),press:pressed()}}
 const k=1-Math.exp(-dt*11);stick.x+=(input.x-stick.x)*k;stick.z+=(input.z-stick.z)*k;
 return{auto:true,hand:true,...W.pilot.steer(dt,false,{side:soft(stick.x),ahead:soft(-stick.z)}),jump:input.jump,press:pressed()}}
const soft=v=>abs(v)<.12?0:Math.sign(v)*((abs(v)-.12)/.88)**1.25; // a small push is a small step
// ---------- the nonsense of a cat ----------
// what is heard and seen of it; `o` is the thing it does it to
function antic(e,o){const p=sim.p;
 if(e==='scratch'){S.scratch();buzz(6);dust.add(p[0]-sin(o.face)*.5,p[1]+.7+Math.random()*.4,p[2]-cos(o.face)*.5,2,o.kind==='rug'?0xd9a07a:0xb99a74,{v:.7,up:.2,s:.1,L:.6,g:-1.5})}
 if(e==='push')S.tok(.06);
 if(e==='purr'){S.purr();hearts.add(p[0],p[1]+.7,p[2],1,0xff8a8f,{v:.15,up:.7,s:.22,L:1.6,g:.1})}
 if(e==='crash'){S.crash();buzz(16);const x=o.x-sin(o.yaw)*.6,z=o.z-cos(o.yaw)*.6;dust.add(x,o.y+.1,z,9,0xb5623c,{v:1.9,up:1.6,s:.13,L:.8,g:-7});dust.add(x,o.y+.1,z,7,0x4a3425,{v:1.2,up:1,s:.15,L:.7,g:-6});startle(6);cat.squash(.6)}
 if(e==='prize'){W.poms+=5;hud();S.bell(8,.06);hearts.add(p[0],p[1]+1,p[2],4,0xffc62e,{v:1.2,up:2,s:.28,L:1,g:-2})}}
// pigeons close by take fright
const startle=far=>{for(const n of W.npc.all)if(n.flock&&n.near<far&&n.flock.alarm<=0){n.flock.alarm=1.2;npcEvent('flutter',n)}};
// the button: a meow is answered by the cats around, and warms whoever stands close
function nonsense(){if(state!=='play'||W.antics.press(sim)!=='meow')return;S.meow(1,.11);startle(4);const p=sim.p;
 W.npc.all.filter(n=>n.near<11&&!n.flock&&!(n.range>1e9)).sort((a,b)=>a.near-b.near).slice(0,3).forEach((n,i)=>setTimeout(()=>{if(state!=='play')return;if(n.kin)S.meow(n.voice||1.6,.06);if(n.kin||n.friendly)hearts.add(n.pos.x,n.pos.y+(n.kin?.8:2),n.pos.z,2,0xff6a72,{v:.4,up:1.2,s:.24,L:.9,g:-.4})},450+i*260))}
function play(dt){
 act=W.antics.step(dt,sim,antic);{const near=!act&&!!W.antics.near(sim);if(near!==W.nearby){W.nearby=near;$('#antic').classList.toggle('near',near)}}
 // any wish of the player ends a nap
 if(act?.pose&&(hand.press||input.jump||abs(input.x)+abs(input.z)>.4||hand.up)&&W.antics.now?.t>.5){W.antics.stop();act=null}
 const inp=act?act.inp:steer(dt),fast=sim.st==='ground'?hypot(sim.v[0],sim.v[2]):0;
 let left=min(dt,.05);while(left>0){const h=min(left,1/60);sim.step(h,inp);left-=h}
 // running into something: a bump, and the streak is over
 if(fast>5&&inp.x*inp.x+inp.z*inp.z>.5&&hypot(sim.v[0],sim.v[2])<2.5){S.clay(.1);view.kick=.07;buzz(12);cat.squash(-.8);W.flow=0;dust.add(sim.p[0],sim.p[1]+.4,sim.p[2],6,0xfff0d4,{v:1.8,up:.8,s:.24,L:.4,g:0})}
 const p=sim.p;for(const e of sim.events){
  if(e.t==='jump'){lesson.did('jump');S.jump();if(e.n>1)S.bell(e.n===2?3:6,.06);cat.squash(.5);dust.add(p[0],p[1]+.1,p[2],5,0xfff0d4,{v:1.4,up:.5,s:.26,L:.45,g:0})}
  if(e.t==='land'){S.land(e.v);view.kick=min(.3,e.v*.016);if(e.v>13)buzz(12);if(W.leap&&sim.on?.kind!=='crate'){flow(2);W.poms+=worth();hud();S.bell(8,.06);dust.add(p[0],p[1]+.5,p[2],8,0xffd36a,{v:2.2,up:2,s:.18,L:.5})}W.leap=null;cat.squash(-min(1,e.v*.07));dust.add(p[0],p[1]+.1,p[2],6,0xfff0d4,{v:2,up:.4,s:.28,L:.5,g:0})}
  if(e.t==='fling'){S.whoosh(.09);S.bell(4,.08);S.bell(7,.08,.09);cat.squash(1);const a=W.L.items.filter(o=>o.l===e.l);if(a.length&&!e.l.full&&a.every(o=>o.got)){e.l.full=1;S.chord();say('סל מלא!',1800);W.poms+=10;hud();for(let k=0;k<3;k++)hearts.add(p[0],p[1]+.8+k*.3,p[2],5,[0xffc62e,0xff5a6a,0x8fd66a][k],{v:2.4,up:3.2,s:.36,L:1.1,g:-3})}}
  if(e.t==='train'){S.bell(5,.12);S.bell(3,.12,.22);S.whoosh(.05);if(!W.rode)say(LEVELS[lev].bell,2200);W.rode=1}
  if(e.t==='clink')S.clay(min(.16,.04+e.v*.015));
  if(e.t==='bounce'){S.bounce();flow(2);buzz(14);{const c=e.q.fx.c;c.poke(p[0],p[1],p[2],2.6,0,-.34,0)}cat.squash(3);dust.add(p[0],p[1]+.2,p[2],8,0xffe2a0,{v:2.4,up:2,s:.2})}
  if(e.t==='stone'){W.water?.ripple(e.q.x,e.q.z,1);W.sn=((time-(W.st||-9)<2.2?W.sn:-1)+1)%11;W.st=time;S.bell(W.sn,.11)}
  if(e.t==='soar'||e.t==='glide')lesson.did('glide');if(e.t==='glide')peek();if(e.t==='glide'||e.t==='boost'||e.t==='line')S.whoosh(e.t==='glide'?.05:.08);
  if(e.t==='ring'){S.bell(6,.1);S.bell(8,.07,.08);S.coo(.03);dust.add(p[0],p[1]+.6,p[2],16,0xffd36a,{v:4,up:1.5,s:.24})}
  if(e.t==='wind')S.whoosh(.1);
  if(e.t==='fall'||e.t==='splash'){W.flow=0;W.leap=null;buzz(45);e.t==='splash'?S.splash():0;S.coo();W.hearts--;hud();if(e.t==='splash')dust.add(p[0],e.y+.2,p[2],22,0xd8f4ee,{v:3,up:5,s:.24,g:-12}),W.water?.ripple(p[0],p[2],2.2)}
  if(e.t==='set'){W.pilot.restart();hand.hop=0;cat.squash(1.5);if(W.hearts<=0){state='out';S.meow(.8,.07);show('out')}}}
 sim.events.length=0;
 // collecting
 for(const o of W.L.items){if(o.got)continue;if(o.t==='pom'&&!o.l){const a=p[0]-o.x,b=p[1]+.5*W.k-o.y,c=p[2]-o.z,d=hypot(a,b,c);if(d<2.1*(W.k<1?.5:1)&&d>.01){const k=min(1,dt*(14-d*4)/d);o.x+=a*k;o.y+=b*k;o.z+=c*k}}const dx=o.x-p[0],dz=o.z-p[2],dy=o.y-p[1]-(o.t==='kit'?0:.3);if(dx*dx+dz*dz>o.r*o.r||abs(dy)>(o.t==='lamp'?2.6:1.9))continue;o.got=true;
  if(o.t==='pom'){flow(1);const was=W.poms;W.poms+=worth();if(floor(W.poms/40)>floor(was/40)){if(W.hearts<3){W.hearts++;say('לב חזר אליך')}S.chord();hearts.add(p[0],p[1]+1.2,p[2],8,0xff4a5e,{v:1.2,up:2.2,s:.4,L:1.3,g:-.6})}W.chain=time-(W.ct||-9)<1.1?min(10,W.chain+1):0;W.ct=time;S.bell(W.chain,.07);dust.add(o.x,o.y,o.z,7,0xff7a6a,{v:1.8,up:1.6,s:.17,L:.5})}
  if(o.t==='lamp'){W.lit++;flow(2);S.bell(4,.1);S.bell(7,.07,.1);dust.add(o.x,o.y+1.7,o.z,14,0xffc24a,{v:1.6,up:2,s:.2,L:1})}
  if(o.t==='kit'){flow(3);buzz(22);W.kmask|=1<<o.i;W.follow.push(o);o.npc.join(W.follow.length-1);o.beam.visible=false;S.meow(1.7);setTimeout(()=>S.meow(1.15,.06),420);hearts.add(o.x,o.y+.9,o.z,7,0xff6a72,{v:1,up:2,s:.42,L:1.3,g:-.6});say(['חתול ראשון חזר','עוד אחד בדרך הביתה','כל השלושה איתך'][W.follow.length-1])}
  if(o.t==='secret'){W.secret=true;o.m.visible=o.gl.visible=false;S.chord();dust.add(o.x,o.y,o.z,30,0xffcf50,{v:3,up:3,s:.26,L:1.2});say('מצאת רימון זהב נסתר')}
  if(W.free&&(o.t==='kit'||o.t==='secret'))keep();
  hud()}
 if(sim.st==='air')for(const q of W.L.plats)if(q.kind==='crate'&&!q.leapt&&p[1]>q.y-.05&&p[1]<q.y+1.7){const[lx,lz]=sim.local(q);if(abs(lx)<q.hx&&abs(lz)<q.hz){q.leapt=1;W.leap=q}}
 streak(dt);
 W.sat=.82+.1*(W.lit/(W.lamps.length||1))+.08*(W.follow.length/3);
 // hints, the first time a toy is near
 if(!W.told&&!lesson.left.length&&sim.s>4&&sim.time>3.2){W.told=1;say(LEVELS[lev].toy,1800)}
 if(W.L.goal&&sim.on===W.L.goal&&sim.st==='ground'){const[lx,lz]=sim.local(W.L.goal);if(lz<W.L.goal.hz-2.6)finish()}
 place(dt)}
const gaze=new Gaze;let act=null; // what the cat is up to
// all that could catch the cat's eye just now
function sights(){const o=[],p=sim.p;for(const q of W.pl)if(!q.got&&hypot(q.x-p[0],q.z-p[2])<9)o.push({p:[q.x,q.y,q.z],pull:1});
 for(const n of W.npc.all)if(n.near<9&&n.range<1e9)o.push({p:[n.pos.x,n.pos.y+(n.body.g?.2:1.3),n.pos.z],pull:n.flock?3:2.4,glad:n.kin});return o}
function animate(dt){
 sight.look(cam);for(const q of W.stones)q?.draw(sight);const p=sim.p,t=time;cat.g.position.set(...p);cat.g.rotation.y=sim.face;cat.g.rotation.z=lerp(cat.g.rotation.z,sim.st==='line'?sim.ln.sw:-view.side*.3,min(1,dt*14));const kn=W.kits.find(o=>!o.got&&hypot(o.x-p[0],o.z-p[2])<9);let look=sim.st==='line'?[-sim.ln.sw*1.3,.05]:null,seen=!look&&!act&&state==='play'?gaze.look(dt,p,sim.face,sights):null;if(seen)look=[clamp(seen.side*.75,-1.1,1.1),clamp(seen.up*.7,-.4,.5)];if(kn){const a=Math.atan2(-(kn.x-p[0]),-(kn.z-p[2]));look=[((a-sim.face+PI*5)%(2*PI)-PI)*.7,.1]}
 if(state==='end')cat.pose(dt,{speed:0,st:'ground',sit:true,t});else{const sp=sim.st==='line'?0:hypot(sim.v[0],sim.v[2]);W.idle=sp<.3&&sim.st==='ground'?(W.idle||0)+dt:0;cat.pose(dt,{speed:W.free?sp*1.9:sp,yaw:sim.face,look,call:W.antics.call>0,...(act?.pose||{}),st:sim.st==='carry'?'air':sim.st==='line'?'ground':sim.st,vy:sim.st==='carry'?-1:sim.v[1],gliding:sim.gliding,side:view.side,climbing:sim.climbing,glad:!!kn||seen?.glad,sit:W.idle>5&&!act||sim.st==='line',t})}
 
 cape.step(dt,t,sim.gliding&&state==='play');
 if((sim.boost>0||sim.go>.6)&&sim.st==='ground'&&Math.random()<(sim.boost>0?.5:.22))dust.add(p[0],p[1]+.12,p[2],1,0xe8cfa8,{v:.7,up:.6,s:.34,L:.5,g:0});
 let by=W.free?sim.floor(p[0],p[2],p[1]+.3):-1e9;if(!W.free)for(const q of W.L.plats){const[lx,lz]=sim.local(q);if(abs(lx)<q.hx&&abs(lz)<q.hz){const y=sim.top(q,lx,lz);if(y<p[1]+.3&&y>by)by=y}}blob.visible=by>-1e8&&sim.st!=='line';blob.position.set(p[0],by+.03*W.k,p[2]);const bh=clamp(1-(p[1]-by)/9,.35,1);blob.scale.setScalar((.7+.5*bh)*W.k);blob.material.opacity=(p[1]-by>.15*W.k?.42:W.free?.36:.24)*bh;
 const H=W.hist;if(!H.length||hypot(H[0][0]-p[0],H[0][1]-p[1],H[0][2]-p[2])>.12){H.unshift([...p,sim.face,sim.st]);if(H.length>90)H.pop()}
 const calmly=sim.st==='ground'&&sim.on&&hypot(sim.v[0],sim.v[2])<1||state==='end';W.rest=calmly?(W.rest||0)+dt:0;
 for(const o of W.kits)o.beam.material.opacity=.16+.08*sin(t*3);
 const at=W.fg.attributes.at;W.lamps.forEach((o,i)=>{const on=o.got||state==='end'&&W.endT*14>hypot(o.x-p[0],o.z-p[2]);o.a=lerp(o.a||0,on?1:0,min(1,dt*4));const fl=.85+.1*sin(t*11+i*3)+.07*sin(t*23+i);o.h.material.opacity=o.a*.5*fl;if(on&&!o.on){o.on=1;if(!W.modern)for(let k=0;k<6;k++)at.setW(o.fi*6+k,((i*.37)%1)*.9+.05);at.needsUpdate=true}});
 {const a=W.lamps.filter(o=>o.a>.02).sort((a,b)=>hypot(a.x-p[0],a.z-p[2])-hypot(b.x-p[0],b.z-p[2]));if(W.evening)a.push(...W.evening.near(p,cam.position));lampL.forEach((l,i)=>{const o=a[i];if(o){l.position.set(o.fx,o.fy+.75,o.fz);l.intensity=lerp(l.intensity,o.a*4.6*(.88+.09*sin(t*12+i)+.06*sin(t*19)),min(1,dt*10))}else l.intensity=0})}
 // only the fruit around the cat is drawn: small in the distance, and gone right in front of the camera
 {const near=W.pm,far=W.pf;near.count=far.count=0;W.pl.forEach((o,i)=>{const d=hypot(o.x-cam.position.x,o.y-cam.position.y,o.z-cam.position.z),k=clamp((d-2.4*W.k)/1.8/W.k)*clamp((80-d)/12);if(o.got||k<=0||state==='end'||d>9&&!sight.has(o.x,o.y,o.z,.6))return;const m=d>13?far:near;Mx.compose(V.set(o.x,o.y-.24*W.k+sin(t*2.4+i*.6)*.09*W.k,o.z),Q.setFromEuler(E3.set(.12,t*1.4+i*.4,.18)),V1.setScalar(4.7*k*W.k));m.setMatrixAt(m.count++,Mx)});for(const m of[near,far])upload(m.instanceMatrix,m.count)}
 for(const o of W.L.items)if(o.t==='secret'&&!o.got){o.m.rotation.y=t*1.5;o.m.position.y=o.y+(sin(t*2)*.12-.3)*W.k}
 // cloth near the cat is alive; far cloth sleeps
 const ball=[p[0],p[1]+.3,p[2],.42];for(const[c,x,z,far=1e9]of W.cloths){const d=hypot(x-p[0],z-p[2]);c.m.visible=d<far;if(d<detail.reach)c.step(dt,t,d<8&&sim.st!=='line'?ball:null)}
 let wn=null,wd=1e9;for(const f of W.L.fx){
  if(f.t==='line'){const l=f.l,on=sim.st==='line'&&sim.ln===l,at=l.at||0,o=f.at||0;f.dip=lerp(f.dip||0,on?.4:.1,min(1,dt*7));
   if(abs(at-o)>1e-4||abs(f.dip-(f.od||0))>.003){f.od=f.dip;const n=(f.pts=rope(l,f.dip,at),f.geo());f.m.geometry.attributes.position.copy(n.attributes.position);f.m.geometry.attributes.position.needsUpdate=true;n.dispose()}
   const vv=(at-o)*l.len/max(dt,.001);f.at=at;f.pt+=((f.ov||0)-vv)*-.02;f.ov=vv;f.pv+=(-f.pt*16-f.pv*2.4)*dt;f.pt=clamp(f.pt+f.pv*dt,-.3,.3);
   const q=linePt(l,at);f.b.position.set(q[0],q[1]+HANG+(l.by||0),q[2]);if(on&&(f.tk=(f.tk||0)+abs(vv)*dt)>1.5){f.tk=0;S.tok(.022)}f.b.rotation.x=f.pt+(on?0:sin(t*1.3+f.l.seed*9)*.02);f.b.rotation.z=(l.sw||0)+(on?0:sin(t*1.1+f.l.seed*7)*.035);f.wh.rotation.x-=vv*dt*4}
  if(f.t==='car')poseCar(f.m,f.car);
  if(f.t==='stone'){f.k=max(0,f.k-dt*.9);f.p.dip=-.13*sin(f.k*PI)*(f.k>0?1:0);f.m.position.y=f.p.y+f.off+f.p.dip;f.m.rotation.z=sin(f.k*9)*.03*f.k}
  if(f.t==='ring'){f.k=max(0,f.k-dt*1.6);f.m.scale.setScalar(1+f.k*.35+sin(t*2.2+f.x)*.025);f.m.children.forEach(()=>0);f.m.rotation.z=t*.4}
  if(f.t==='home'&&W.sails)W.sails.rotation.z=-t*.42;if(f.t==='wind'){const d=hypot(f.x-p[0],f.z-p[2]);if(d<wd){wd=d;wn=f}}if(f.t==='home')f.m.material.opacity=.16+.05*sin(t*2.2)}
 if(wn)gusts.material.uniforms.o.value.set(wn.x,wn.y-1,wn.z);else gusts.material.uniforms.o.value.y=-999;
 creatures(dt,t);
 // the dove leads the way, or carry the cat back
 const wait=W.kits.find(o=>!o.got&&hypot(o.x-p[0],o.z-p[2])<15),q=wait?[wait.x,wait.y,wait.z]:sim.along(sim.s+9.5);
 Object.assign(W.world,{lead:q,resting:W.rest>.12,home:state==='end',thrift:level>1,sight,eye:cam.position});W.npc.update(W.world,dt,t);dove.update(W.world,dt,t);

 U.uSat.value=lerp(U.uSat.value,W.sat,min(1,dt*2.5));dust.step(dt);hearts.step(dt);const k=R.domElement.height*.9;for(const m of[motes,wisps,gusts])m.material.uniforms.k.value=k;Evening.size(k);motes.material.uniforms.c.value.copy(cam.position);
 {const f=W.free?shade.half*.45:11;sun.target.position.set(p[0]-sin(view.yaw)*f,p[1],p[2]-cos(view.yaw)*f)}const tx=shade.half*2/sun.shadow.mapSize.x;sun.target.position.set(Math.round(sun.target.position.x/tx)*tx,Math.round(sun.target.position.y/tx)*tx,Math.round(sun.target.position.z/tx)*tx);sun.position.copy(sun.target.position).addScaledVector(W.sunDir,75)}

// ---------- the evening ends: light spreads over the neighbourhood ----------
// roaming has no end, so what was found is kept at once
function keep(){const d=save.done[lev]||{};save.done[lev]={...d,k:(d.k||0)|W.kmask,s:!!d.s||W.secret};store()}
function finish(){
 state='end';show(null);W.endT=0;const d=save.done[lev]||{},t=sim.time,first=!save.done[lev];
 W.res={t,first,best:!d.t||t<d.t,newSecret:W.secret&&!d.s};save.done[lev]={...d,t:d.t?min(d.t,t):t,k:(d.k||0)|W.kmask,l:max(d.l||0,W.lit),s:!!d.s||W.secret,p:max(d.p||0,W.poms)};store();
 U.uWaveC.value.set(...sim.p);U.uWaveR.value=0;S.chord();setTimeout(()=>S.meow(1,.08),900);
 for(const f of W.L.fx)if(f.t==='ring')f.m.visible=false;const p=sim.p;W.floaters=[];for(let i=0;i<(calm?10:34);i++){const g=glow(i%3?0xffb648:0xffe0a0,1.1+Math.random()*1.2,.85);const a=Math.random()*6.28,r=6+Math.random()*34;g.position.set(p[0]+cos(a)*r,p[1]-5-Math.random()*8,p[2]+sin(a)*r);g.v=.8+Math.random()*1.3;W.g.add(g);W.floaters.push(g)}
 const run=W;setTimeout(()=>{if(state==='end'&&W===run)results()},calm?1200:4200)}
function ending(dt){W.endT+=dt;const e=W.endT,p=sim.p;U.uWaveR.value=e*e*7+e*9;for(const g of W.floaters)g.position.y+=g.v*dt;
 const D=LEVELS[lev],k=smooth(clamp(e/4)),y=W.tdir,s=sin(y+.32*k),c=cos(y+.32*k),r=lerp(view.D,lerp(5.2,5.8,tall),k);
 V.set(p[0]+s*r,p[1]+lerp(4.3,1.75,k),p[2]+c*r);cam.position.lerp(V,min(1,dt*3));{const wide=(1-tall)*k,a=y+.32*k-wide*.30,q=9*Math.tan(lerp(-.2,lerp(-.16,-.47,tall),k));V.set(p[0]+s*r-sin(a)*9,p[1]+lerp(4.3,1.75,k)+q,p[2]+c*r-cos(a)*9)}view.look.lerp(V,min(1,dt*3));cam.lookAt(view.look);sim.face=turnTo(sim.face,y+PI+.25,dt*(e>1?5:0));if(!W.hop&&e>1.5){W.hop=1;cat.squash(3);hearts.add(p[0],p[1]+1.2,p[2],9,0xff5a6a,{v:1.2,up:2.4,s:.4,L:1.5,g:-.6})}}
const mmss=t=>`${floor(t/60)}:${String(floor(t%60)).padStart(2,'0')}`;
function results(){const D=LEVELS[lev],r=W.res,last=tour.runs.every(i=>save.done[i]);const end=tour.after(lev)===undefined;$('#next').textContent=end?'למפת העיר':'למקום הבא';$('#eMap').hidden=end;$('#rT').textContent=last?'כל החתולים בבית':'השכונה מוארת';$('#rN').textContent=D.name;
 $('#rS').innerHTML=`<div><b dir="ltr">${W.lit}/${W.lamps.length}</b>פנסים</div><div><b>${W.poms}</b>רימונים</div><div><b dir="ltr">${mmss(r.t)}</b>${r.best&&!r.first?'שיא חדש':'זמן'}</div>`;
 $('#rI').innerHTML=(r.first?`<img src="${D.item[1]}" alt=""><span>נוסף לאלבום: ${D.item[0]}</span>`:'')+(r.newSecret?`<img class="p" src="ui/pom.webp" alt=""><span>רימון זהב</span>`:'');$('#rI').hidden=!r.first&&!r.newSecret;$('#rK').innerHTML=[0,1,2].map(j=>`<i class="${W.kmask>>j&1?'on':''}" style="--i:${j}">${CATICON}</i>`).join('');$('#next').hidden=false;$('#end').classList.toggle('fin',last);show('end')}

// ---------- the city as a small model on a table ----------
let map=null,mapSel=0;
// the true hills, houses and walls between the entrance to the city and the Old City, small enough for a table
function buildMap(){
 const g=new T.Group,k=.0044,X0=-5250,X1=3650,Z0=-1500,Z1=4750,Y=(x,z)=>(dem(x,z)-775)*k*1.5;map={g,spots:[]};mapS.add(g);const ms=new T.DirectionalLight(0xffcf98,3.4),mh=new T.HemisphereLight(0xb8c8f0,0xc08a5c,.6);ms.position.set(-9,8,2);ms.castShadow=true;ms.shadow.mapSize.set(2048,2048);Object.assign(ms.shadow.camera,{left:-11,right:11,top:11,bottom:-11,near:-8,far:36});ms.shadow.normalBias=.015;mapS.background=C(0x8fbcd4);mapS.add(ms,mh,ms.target);map.sun=ms;
 const n=260,p=[],c=[],ix=[],r=rng(77);for(let i=0;i<=n;i++)for(let j=0;j<=n;j++){const x=lerp(X0,X1,i/n),z=lerp(Z0,Z1,j/n);p.push(x*k,Y(x,z),z*k);const q=C(0xcdb48c).lerp(C(0x76834f),clamp((770-dem(x,z))/60)*.75+r()*.15);c.push(q.r,q.g,q.b)}for(let i=0;i<n;i++)for(let j=0;j<n;j++){const a=i*(n+1)+j,b=a+n+1;ix.push(a,a+1,b,b,a+1,b+1)}
 const edge=[];for(let i=0;i<=n;i++)edge.push(i*(n+1));for(let j=1;j<=n;j++)edge.push(n*(n+1)+j);for(let i=n-1;i>=0;i--)edge.push(i*(n+1)+n);for(let j=n-1;j>=0;j--)edge.push(j);
 const low=p.length/3,rock=C(0x9c7a55);for(const e of edge){for(const y of[p[e*3+1],-3]){p.push(p[e*3],y,p[e*3+2]);c.push(rock.r,rock.g,rock.b)}}for(let i=0;i<edge.length-1;i++){const a=low+i*2;ix.push(a,a+1,a+2,a+2,a+1,a+3)}
 const all={uSat:{value:1},uWaveC:{value:new T.Vector3},uWaveR:{value:-99},uTime:U.uTime},tg=new T.BufferGeometry;tg.setAttribute('position',new T.Float32BufferAttribute(p,3));tg.setAttribute('color',new T.Float32BufferAttribute(c,3));tg.setIndex(ix);tg.computeVertexNormals();const land=new T.Mesh(tg,live(new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:1}),'plain',all));land.receiveShadow=true;g.add(land);
 const mm=materials(all),bd=new Bins,lm=new Bins,cx=(X0+X1)/2*k,cz=(Z0+Z1)/2*k,wx=(X1-X0)*k,wz=(Z1-Z0)*k;bd.add(box(0,-3.4,0,wx+.5,.5,wz+.5,0x9a6a44,5),cx,0,cz);g.add(bd.mesh(mm));
 // each neighbourhood is its own small group, grey until it is lit
 const G=LEVELS.map(()=>({u:{...all,uSat:{value:1}},b:new Bins})),F=CITY.fb,add=(x,z,w,h,l,yaw)=>{if(x<X0+20||x>X1-20||z<Z0+20||z>Z1-20)return;let o=lm,d=1e9;LEVELS.forEach((L,i)=>{const e=hypot(x-L.at[0],z-L.at[1]);if(e<L.size&&e<d){d=e;o=G[i].b}});const q=abs(x*7+z*3)%5|0,red=h<13&&(x*13+z*7|0)%3===0;o.add(box(0,-9,0,w,h*1.5+9,l,[0xf6e6c8,0xf0dcb8,0xfaecd2,0xecd2a8,0xfff2dc][q],4),x*k,Y(x,z),z*k,yaw,k);if(red){const m=new T.ConeGeometry(.72,.05,4).rotateY(PI/4).scale(w*k,.9,l*k);o.geo(m,new T.Matrix4().makeRotationY(yaw).setPosition(x*k,Y(x,z)+(h*1.5)*k+.022,z*k),0xb4583c,'clay')}};
 for(let i=0;i<F.length;i+=6)add(F[i],F[i+1],max(9,F[i+2]*.92),F[i+4],max(9,F[i+3]*.92),-F[i+5]/100);
 for(const w of CITY.walls){let x=0,z=0,px=null,pz;for(let i=0;i<w.length-2;i+=2){x+=w[i]/10;z+=w[i+1]/10;if(px!==null){const l=hypot(x-px,z-pz),mx=(x+px)/2,mz=(z+pz)/2;if(l>1&&mx>X0&&mx<X1&&mz>Z0&&mz<Z1)lm.add(box(0,-14,0,7,34,l+4,0xe0c896,3),mx*k,Y(mx,mz),mz*k,Math.atan2(x-px,z-pz),k)}px=x;pz=z}}
 const A=CITY.at,cy=(q,r0,r1,h,y0,c,n='plaster')=>lm.geo(new T.CylinderGeometry(r1*k,r0*k,h*k,16),new T.Matrix4().makeTranslation(q[0]*k,Y(...q)+(y0+h/2)*k,q[1]*k),c,n),ball=(q,r0,y0,c,n)=>lm.geo(new T.SphereGeometry(r0*k,20,10,0,2*PI,0,PI/2),new T.Matrix4().makeTranslation(q[0]*k,Y(...q)+y0*k,q[1]*k),c,n);
 cy(A.rock,34,34,20,0,0x2f6f9a,'paint');ball(A.rock,24,26,0xffc24a,'gold');cy(A.rock,23,23,8,18,0x2f7fa0,'paint');cy(A.hurva,16,16,30,0,0xf0e4ca);ball(A.hurva,14,30,0xffffff,'plaster');cy(A.dormition,20,20,30,0,0xe2d3ae);cy(A.dormition,22,1,24,30,0x5f676b,'bronze');cy(A.sepulchre,17,17,24,0,0xe0d3b6);ball(A.sepulchre,17,24,0x7f878a,'bronze');cy([1441,1003],6,5,58,0,0xf0e2c0);
 cy(A.ymca,9,8,62,0,0xe9d9b8);g.add(lm.mesh(mm));
 LEVELS.forEach((L,i)=>{const m=G[i].b.mesh(materials(G[i].u));g.add(m);const[x,z]=L.at,y=Y(x,z),pin=new T.Group,ball=new T.Mesh(new T.SphereGeometry(.3,18,12),new T.MeshPhysicalMaterial({color:0xffffff,roughness:.28,clearcoat:1,clearcoatRoughness:.15})),stem=new T.Mesh(new T.CylinderGeometry(.02,.02,.9,6),new T.MeshStandardMaterial({color:0xa87838,metalness:.8,roughness:.35}));ball.position.y=1;stem.position.y=.5;pin.add(ball,stem);pin.gl=glow(0xffb840,2.4,0);pin.gl.position.y=1;pin.add(pin.gl);pin.position.set(x*k,y,z*k);g.add(pin);map.spots.push({u:G[i].u,pin,ball,p:new T.Vector3(x*k,y+1,z*k)})});
 // a trail of stepping stones winds from stage to stage over the city
 const dg=new T.CylinderGeometry(.075,.09,.05,14),up=new T.Matrix4;map.trail=[];for(let i=0;i<tour.runs.length-1;i++){const a=map.spots[tour.runs[i]].p,b=map.spots[tour.runs[i+1]].p,d=hypot(b.x-a.x,b.z-a.z),n=max(3,round(d/max(.27,d/40))),w=(i%2?1:-1)*min(.9,d*.2),pts=[];for(let j=1;j<n;j++){const t=j/n,o=sin(t*PI*(d>4?2:1))*w,x=lerp(a.x,b.x,t)-(b.z-a.z)/d*o,z=lerp(a.z,b.z,t)+(b.x-a.x)/d*o;if(min(hypot(x-a.x,z-a.z),hypot(x-b.x,z-b.z))>.22)pts.push([x,z])}
  const q=new T.InstancedMesh(dg,new T.MeshStandardMaterial({roughness:.5}),pts.length);pts.forEach(([x,z],j)=>q.setMatrixAt(j,up.makeTranslation(x,Y(x/k,z/k)+.11,z)));q.castShadow=true;g.add(q);map.trail.push(q)}
 map.view=new MapView(cam,()=>state==='map',()=>{const q=map.spots[mapSel].p;return[q.x+g.position.x,q.z+g.position.z]},[wx/2-2,wz/2-1.6]);g.position.set(-cx,0,-cz)}
const PAW=$('#bRoam svg').outerHTML; // free roaming has its own mark: it is no part of the numbered way
const LOCK='<svg viewBox="0 0 24 24"><path d="M7 10V7a5 5 0 0110 0v3h1.500v10h-13V10zm2.600 0h4.800V7a2.400 2.400 0 00-4.800 0z"/></svg>';
function toMap(){clear();sides();cam.near=.25;state='map';size();cat.g.visible=false;for(const o of[dove.body.g,blob])o.visible=false;palette(0);if(!map)buildMap();mapSel=toMap.keep??tour.waiting();toMap.keep=null;S.air({birds:.12,wind:.05});
 map.spots.forEach((s,i)=>{const d=save.done[i];s.u.uSat.value=d?1:tour.open(i)?.5:.12;s.ball.material.color.set(d?0xffc64a:tour.open(i)?0xd2343f:0xb9aca0);s.pin.gl.material.opacity=d?.6:0;s.ball.visible=s.pin.children[1].visible=false});map.trail.forEach((q,i)=>q.material.color.set(save.done[tour.runs[i]]?0xffc62e:0xfff4dc));map.ox=map.oz=0;map.lx=map.lz=undefined; // the camera opens on the chosen place
 const box=$('#pins'),next=tour.waiting();box.innerHTML='';tour.order.forEach(i=>{const L=LEVELS[i],d=save.done[i],o=tour.open(i),b=el('button','pin'+(L.roam?' roam':d?' done':o?'':' lock'),(i===next&&!save.done[i]?`<em>${tour.ready.some(j=>save.done[j])?'הבא במסלול':'מתחילים כאן'}</em>`:'')+`<span>${L.roam?PAW:o?tour.number(i):LOCK}</span>`+(o?`<u>${[0,1,2].map(j=>`<i class="${(d?.k||0)>>j&1?'on':''}">${CATICON}</i>`).join('')}</u>${L.hard?effort(L.hard):''}`:''));b.setAttribute('aria-label',L.name+(o&&L.hard?`, ${EFFORT[L.hard]}`:''));b.onclick=()=>{S.click();mapSel=i;map.view.center();card()};box.append(b);map.spots[i].b=b});card();show('map')}
const EFFORT=['','קל','בינוני','מאתגר'],effort=n=>`<s class="e${n}">${'<i></i>'.repeat(3)}</s>`; // how hard a place is, as one to three bars
function card(){const L=LEVELS[mapSel],d=save.done[mapSel],o=tour.open(mapSel);$('#mN').textContent=L.name;$('#mD').textContent=o?L.toy:'המקום הזה עוד נבנה';
 $('#mS').innerHTML=!o?'':(L.hard?`<span class="hard">${effort(L.hard)}${EFFORT[L.hard]}</span>`:'')+(d?`<span>${bits(d.k)}/3 חתולים</span>${d.t?`<span dir="ltr">${mmss(d.t)}</span>`:""}<span>${d.s?'רימון הזהב נמצא':'יש סוד שעוד לא נמצא'}</span>`:'');$('#mS').hidden=!o;$('#go').disabled=!o;$('#go').textContent=!o?'בקרוב':d?'לצאת שוב':'יוצאים לדרך';map.spots.forEach((s,i)=>s.b?.classList.toggle('sel',i===mapSel))}
function mapFrame(dt){const s=map.spots[mapSel],v=map.view,[px,pz]=v.place(),first=map.lx===undefined,k=first?1:1-Math.exp(-dt*(v.held?24:4));map.lx=lerp(map.lx??0,px+v.x,k);map.lz=lerp(map.lz??0,pz+v.z,k);map.zoom=lerp(map.zoom??v.zoom,v.zoom,first?1:1-Math.exp(-dt*24));map.sun.target.position.set(map.lx,0,map.lz);map.sun.position.set(map.lx-9,8,map.lz+2);
 const n=map.zoom,a=sin(time*.18)*.05,r=lerp(6.4,7.6,tall)*n,side=-1.5*(1-tall)*n,up=lerp(5.4,8.4,tall)*n;v.far=hypot(up,r)/n;v.pitch=up/hypot(up,r);cam.position.set(map.lx+sin(a)*r+side,up,map.lz+cos(a)*r+lerp(0,.8,tall)*n);cam.lookAt(map.lx+side,(s.p.y-.6)*min(1,n),map.lz+lerp(.2,1.5,tall)*n);
 map.spots.forEach(q=>{V.copy(q.p).add(map.g.position);V.y-=.72;const f=clamp(lerp(8.4,11,tall)/V.distanceTo(cam.position),.42,1.1);V.project(cam);q.b.style.transform=`translate(${(V.x*.5+.5)*innerWidth}px,${(-V.y*.5+.5)*innerHeight}px) scale(${f})`;q.b.style.zIndex=round(f*50)})}

// ---------- album and postcards ----------
function album(){$('#aI').innerHTML=tour.runs.map(i=>{const L=LEVELS[i],d=save.done[i];return`<div class="${d?'':'no'}"><img src="${L.item[1]}" alt=""><span>${d?L.item[0]:'?'}</span><img class="p ${d?.s?'':'no'}" src="ui/pom.webp" alt="${d?.s?'רימון זהב נמצא':'רימון זהב חסר'}"></div>`}).join('');
 const cs=tour.ready.map(i=>[i,save.done[i]?.card]).filter(q=>q[1]);$('#aC').innerHTML=cs.length?cs.map(([i,c])=>`<img src="${c}" alt="גלויה: ${LEVELS[i].name}">`).join(''):'<p>עוד אין גלויות. בזמן המשחק לוחצים על המצלמה.</p>';$('#aN').textContent=`${saved()} מתוך ${tour.ready.length*3} חתולים בבית`;show('album')}
let photo=null,shot=null;
function photoMode(){$('#say').classList.remove('on');photo={yaw:sim.face+PI-.55,pit:.16,d:4.6,from:state};$('#zoom').value=4.6;state='photo';show('photo')}
function photoFrame(){const p=sim.p,h=p[1]+.9*W.k,d=photo.d*W.k;cam.position.set(p[0]+sin(photo.yaw)*cos(photo.pit)*d,h+sin(photo.pit)*d,p[2]+cos(photo.yaw)*cos(photo.pit)*d);V.set(p[0],h+.04*W.k+d*.05,p[2]);cam.lookAt(V)}
function snap(){draw();const w=1080,h=1350,c=document.createElement('canvas');c.width=w;c.height=h;const g=c.getContext('2d');g.fillStyle='#fbf0da';g.fillRect(0,0,w,h);const m=54,iw=w-2*m,ih=1010,s=R.domElement,k=max(iw/s.width,ih/s.height),sw=iw/k,sh=ih/k;g.drawImage(s,(s.width-sw)/2,(s.height-sh)/2,sw,sh,m,m,iw,ih);
 g.fillStyle='#e8b23a';g.fillRect(w/2-60,1112,120,8);g.direction='rtl';g.textAlign='center';g.fillStyle='#6b3423';g.font='900 66px Frank';g.fillText(LEVELS[lev].name,w/2,1236);g.fillStyle='#a0603c';g.font='600 34px Fredoka';g.fillText('ירושלים',w/2,1294);
 shot=c;const t=document.createElement('canvas');t.width=324;t.height=405;t.getContext('2d').drawImage(c,0,0,324,405);save.done[lev]={...save.done[lev]};const th=t.toDataURL('image/jpeg',.72);if(save.done[lev].t)save.done[lev].card=th;else{delete save.done[lev];W.card=th}store();S.shutter();$('#pcI').src=c.toDataURL('image/jpeg',.9);show('postcard')}
// the postcard is saved by claude.ai's own way when the game runs there, and as an ordinary download anywhere else
let saver=null;window.claude?.use?.('downloads').then(d=>saver=d).catch(()=>{});
function saveCard(q){const filename=`jerusalem-cat-${tour.number(lev)}.jpg`;if(saver)return saver.save({filename,data:q});const a=Object.assign(document.createElement('a'),{href:URL.createObjectURL(q),download:filename});a.click();setTimeout(()=>URL.revokeObjectURL(a.href),6e4)}
$('#dl').hidden=!!window.claude&&!window.claude.use;$('#dl').onclick=()=>shot?.toBlob(async q=>{try{await saveCard(q);say('הגלויה נשמרה')}catch{}},'image/jpeg',.92);

// ---------- screens and controls ----------
function show(id){document.querySelectorAll('.scr').forEach(e=>e.hidden=e.id!==id);$('#hud').hidden=!(state==='play');if(state!=='play'){input.x=input.z=0;input.jump=false}}
// the curtain stays until every picture has arrived, or for eight seconds at most
let busy=false,quiet=[];T.DefaultLoadingManager.onStart=()=>{busy=true};T.DefaultLoadingManager.onLoad=()=>{busy=false;quiet.splice(0).forEach(f=>f())};
const settled=()=>new Promise(r=>{if(!busy)return r();quiet.push(r);setTimeout(r,8000)});
const painted=()=>new Promise(r=>requestAnimationFrame(()=>setTimeout(r))); // lets the bar move before a long piece of work
// Everything a place will show is made ready behind the loading screen, or the first sight of a gazelle would stop the picture for a moment.
// The shaders are built for the buffer the game is drawn into: for the bare screen they are other shaders
const shaders=()=>{twins(sceneA);twins(back);nightfall(W.night,sceneA,back);const was=R.getRenderTarget();R.setRenderTarget(post.rt);const done=[R.compileAsync(sceneA,cam),R.compileAsync(back,far)];R.setRenderTarget(was);return Promise.race([Promise.all(done),new Promise(r=>setTimeout(r,8000))])};
// one picture of a single pixel with all there is in it, near and far, hidden and shown: it also sends every shape and texture to the graphics chip
function warm(){const all=[];for(const s of[sceneA,back])s.traverse(o=>{if(o===s||o.isLight)return;all.push([o,o.visible,o.frustumCulled]);o.visible=true;o.frustumCulled=false});
 const v=post.rt.viewport,[w,h]=[v.z,v.w];v.z=v.w=1;try{draw()}finally{v.z=w;v.w=h;for(const[o,a,b]of all){o.visible=a;o.frustumCulled=b}}W.L.scatter.age=0}
// what this player has not learned yet of the way they chose to play
const way=()=>save.tilt?'tilt':document.body.classList.contains('keys')?save.stick?'stickKeys':'keys':save.stick?'stick':'swipe';
function teach(){if(W.free){lesson.stop();setTimeout(()=>state==='play'&&say(LEVELS[lev].toy,3200),500);return}const how=W.how=way();lesson.words=lesson.of(how);if(save.taught!==2||save.stick&&!save.taughtStick||save.tilt&&!save.taughtTilt)lesson.start(how,save.taught===1?['glide']:MOVES);else{lesson.stop();setTimeout(()=>state==='play'&&say(LEVELS[lev].name,1500),400)}}
async function begin(i){Loading.stage(`טוען את ${LEVELS[i].name}…`);show('wait');$('#iris').className='shut';await Promise.all([loadPlace(placeOf(i)),loadSky(SK[placeOf(i)]||0),LEVELS[i].beasts&&loadBeasts(),LEVELS[i].lion&&loadLion(LEVELS[i].lion)]);Loading.step(.3);await painted();load(i);Loading.step(.65);await painted();await shaders();Loading.step(.85);await settled();warm();Loading.step(1);await new Promise(r=>setTimeout(r,calm?60:420));state='play';hand.press=hand.rest=false;tilt.center();pace.start();show(null);document.activeElement?.blur();window.focus();requestAnimationFrame(()=>$('#iris').className='');teach()}
const tap=(s,f)=>$(s).addEventListener('click',()=>{S.click();f()});
// sound may only begin after a touch or a key
let woke=0;const wake=()=>{S.start();if(++woke>2)for(const t of['pointerup','touchend','keydown'])removeEventListener(t,wake,true)};for(const t of['pointerup','touchend','keydown'])addEventListener(t,wake,true);
const first=tour.waiting(),go=()=>tour.ready.some(i=>save.done[i])?toMap():begin(first),enter=()=>!save.chose&&navigator.maxTouchPoints>0?choose():go(); // a new player starts to run at once; whoever was here before chooses on the map
tap('#go',()=>tour.open(mapSel)&&begin(mapSel));tap('#bRoam',()=>begin(LEVELS.findIndex(L=>L.roam)));tap('#bAlbum',album);tap('#aX',()=>{state==='map'?show('map'):toMap()});
tap('#bPause',()=>{state='pause';show('pause')});tap('#res',()=>{S.pause(false);tilt.center();state='play';show(null);if(W.how!==way())teach()});tap('#again',()=>begin(lev));tap('#quit',()=>{toMap.keep=lev;toMap()});
tap('#bCam',photoMode);tap('#phX',()=>{state=photo.from;show(state==='end'?'end':null)});tap('#phS',snap);tap('#pcX',()=>{state=photo.from;show(state==='end'?'end':null)});
tap('#oAgain',()=>begin(lev));tap('#oMap',()=>{toMap.keep=lev;toMap()});tap('#next',()=>{const n=tour.after(lev);if(n===undefined){toMap.keep=tour.beside(lev,1);return toMap()}begin(n)});tap('#eCam',photoMode);tap('#eMap',()=>toMap());tap('#eAgain',()=>begin(lev));
document.querySelectorAll('.mute').forEach(b=>b.addEventListener('click',()=>{save.mute=!save.mute;S.mute(save.mute);store();lab()}));const lab=()=>document.querySelectorAll('.mute').forEach(b=>b.textContent=save.mute?'להפעיל צליל':'להשתיק');lab();
// roaming is always done with the thumb, whatever steers the runs
const sides=()=>{const free=!!W?.free;for(const[name,on]of[['swap',save.swap],['auto',!save.stick&&!free],['tilt',save.tilt&&!free],['free',free]])document.body.classList.toggle(name,!!on);$('#hand').textContent=save.swap?'כפתור הקפיצה משמאל':'כפתור הקפיצה מימין';document.querySelectorAll('.ctl').forEach(b=>b.textContent=save.tilt?'שליטה: הטיית הטלפון':save.stick?'שליטה: ג׳ויסטיק':'שליטה: החלקות')};sides();
// joystick, swipes, tilt, and round again. The phone may refuse the tilt: then the button says so, and it is the joystick again
const control=(thumb,tilted)=>{save.stick=thumb;save.tilt=tilted;if(!tilted)tilt.stop();input.x=input.z=stick.x=stick.z=0;store();sides()};
const lean=async()=>{if(!await tilt.start())control(true,false)};
// the first launch on a phone: the player picks how to play, tries it for a moment in the lesson, and is not asked again. Later the same screen is behind the button of the steering
let asked=null;const choose=from=>{asked=from;const D=window.DeviceOrientationEvent;show('choose');document.querySelectorAll('.pick').forEach(b=>{const how=b.dataset.how;b.hidden=how==='tilt'&&!D;b.classList.toggle('now',!!from&&how===(save.tilt?'tilt':save.stick?'stick':'swipe'))})};
document.querySelectorAll('.pick').forEach(b=>b.addEventListener('click',async e=>{e.stopPropagation();S.click();const how=b.dataset.how;
 if(how==='tilt'){if(!await tilt.start()){b.disabled=true;b.lastElementChild.textContent='אין גישה לחיישן. בוחרים דרך אחרת';return}control(true,true)}else control(how==='stick',false);
 save.chose=1;store();asked?show(asked):go()}));
addEventListener('click',()=>{if(save.tilt&&!tilt.on)lean()}); // each visit the phone wants a tap before it tells how it is held
document.querySelectorAll('.ctl').forEach(b=>b.addEventListener('click',e=>{e.stopPropagation();S.click();choose(state)}));tap('#hand',()=>{save.swap=!save.swap;store();sides()});
let joyId=null,jx=0,jy=0,drag=null;const joy=$('#joy'),knob=$('#knob'),jb=$('#jump');
const pad=$('#pad');pad.addEventListener('pointerdown',e=>{if(save.tilt&&!W?.free){hand.rest=true;return}if(joyId!==null||!save.stick&&!W?.free)return;joyId=e.pointerId;pad.setPointerCapture(joyId);jx=e.clientX;jy=e.clientY;joyAt();joy.classList.add('on');});
pad.addEventListener('pointermove',e=>{if(e.pointerId!==joyId)return;let x=e.clientX-jx,y=e.clientY-jy;
 const l=hypot(x,y),m=64;if(l>m){if(l>m*1.6){const k=(l-m*1.6)/l;jx+=x*k;jy+=y*k;joyAt()}x*=m/l;y*=m/l}knob.style.transform=`translate(${x*.72}px,${y*.72}px)`;input.x=x/m;input.z=y/m});
const running=f=>(...a)=>{if(!save.stick&&!W.free&&state==='play')f(...a)};
const strokes={side:running(d=>{W.pilot.step(d);lesson.did('side');S.whoosh(.035);if(sim.st==='ground')dust.add(sim.p[0],sim.p[1]+.1,sim.p[2],3,0xfff0d4,{v:1.1,up:.3,s:.22,L:.35,g:0})}),up:running(()=>{press();hand.up=true}),down:running(()=>{hand.up=false;hand.hop=0;if(sim.st==='air')hand.dive=true;else input.z=1}),lift(){hand.up=false;if(!save.stick&&!W?.free)input.z=0}},swipe=new Swipe(pad,strokes);
const joyAt=()=>{const r=pad.getBoundingClientRect();joy.style.left=jx-r.left+'px';joy.style.top=jy-r.top+'px'};const joyUp=e=>{hand.rest=false;if(e&&e.pointerId!==joyId)return;joyId=null;input.x=input.z=0;knob.style.transform='';joy.classList.remove('on');joy.style.left=joy.style.top=''};pad.addEventListener('pointerup',joyUp);pad.addEventListener('pointercancel',joyUp);
const ab=$('#antic');ab.addEventListener('pointerdown',e=>{e.stopPropagation();ab.setPointerCapture(e.pointerId);nonsense()});jb.addEventListener('pointerdown',e=>{jb.setPointerCapture(e.pointerId);input.jump=true;press();jb.classList.add('on')});for(const t of['pointerup','pointercancel','lostpointercapture'])jb.addEventListener(t,()=>{input.jump=false;jb.classList.remove('on')});
canvas.addEventListener('pointerdown',e=>{drag=[e.clientX,e.clientY,e.pointerId]});for(const t of['pointerup','pointercancel'])addEventListener(t,e=>{if(drag?.[2]===e.pointerId)drag=null});addEventListener('pointermove',e=>{if(drag?.[2]!==e.pointerId)return;const dx=e.clientX-drag[0],dy=e.clientY-drag[1];drag=[e.clientX,e.clientY,e.pointerId];if(state==='play'&&W.free){view.yaw-=dx*.006;view.pit=clamp(view.pit+dy*.004,.05,1);view.held=1.6}if(state==='photo'){photo.yaw-=dx*.008;photo.pit=clamp(photo.pit+dy*.005,-.05,1.1)}});
addEventListener('wheel',e=>{if(state==='photo')photo.d=clamp(photo.d+e.deltaY*.01,2.4,16)},{passive:true});
$('#zoom').addEventListener('input',e=>photo.d=+e.target.value);
const touch=v=>{document.body.classList.toggle('keys',!v)};touch(matchMedia('(pointer:coarse)').matches||navigator.maxTouchPoints>0&&!matchMedia('(pointer:fine)').matches);addEventListener('pointerdown',e=>{if(e.pointerType==='touch')touch(true)},true);
let padJ=false,padB=0;function gamepad(){const g=[...navigator.getGamepads?.()||[]].find(Boolean);if(!g)return;const b=i=>g.buttons[i]?.pressed;let x=g.axes[0]||0,z=g.axes[1]||0;if(b(14))x=-1;if(b(15))x=1;if(b(12))z=-1;if(b(13))z=1;const any=hypot(x,z)>.18;if(state==='play'){if(any){input.x=x;input.z=z;W.gp=1;touch(false)}else if(W.gp){input.x=input.z=0;W.gp=0}const j=b(0)||b(1);if(j!==padJ){input.jump=j;padJ=j;if(j)press()}}const m=b(0)?1:b(9)?2:0;if(m&&!padB){if(state!=='play'&&m===1)[...document.querySelectorAll('.scr:not([hidden]) .btn')].find(e=>!e.disabled&&!e.hidden)?.click();else if(m===2)(state==='play'?$('#bPause'):$('#res')).click()}padB=m}
const kd={};const kb=()=>{const l=kd.ArrowLeft||kd.KeyA,r=kd.ArrowRight||kd.KeyD,u=kd.ArrowUp||kd.KeyW,d=kd.ArrowDown||kd.KeyS;if(joyId===null){input.x=(r?1:0)-(l?1:0);input.z=(d?1:0)-(u?1:0)}input.jump=!!kd.Space};
addEventListener('keydown',e=>{touch(false);if(e.code==='Escape'&&state==='pause'){$('#res').click();return}if(state==='map'&&(e.code==='ArrowLeft'||e.code==='ArrowRight')){mapSel=tour.beside(mapSel,e.code==='ArrowRight'?1:-1);card()}if(state!=='play')return;kd[e.code]=true;kb();if(!e.repeat){if(e.code==='Space')press();if(e.code==='KeyE'||e.code==='KeyM')nonsense();const d={ArrowLeft:-1,KeyA:-1,ArrowRight:1,KeyD:1}[e.code];if(d)strokes.side(d);if(e.code==='ArrowUp'||e.code==='KeyW')strokes.up()}if(e.code==='Space'||e.code.startsWith('Arrow'))e.preventDefault();if(e.code==='Escape')$('#bPause').click()});addEventListener('blur',()=>{for(const k in kd)kd[k]=false;hand.up=false;kb()});addEventListener('keyup',e=>{kd[e.code]=false;if(e.code==='ArrowUp'||e.code==='KeyW')hand.up=false;if(state==='play')kb()});
for(const t of['touchmove','gesturestart','contextmenu','dblclick'])document.addEventListener(t,e=>{if(!e.target.closest?.('.scroll,input,#pcI'))e.preventDefault()},{passive:false});
// a phone may take the graphics chip away while the game is in the background: stop, and when it is back draw again what lived only there
// The phone was locked, or another window came to the front: nobody may tell that the fingers and the keys were lifted, so all are let go
function letGo(){joyUp();swipe.drop();drag=null;for(const k in kd)kd[k]=false;kb();hand.press=hand.up=hand.dive=false;hand.hop=0;jb.classList.remove('on')}
function halt(){letGo();if(state==='play'){state='pause';show('pause')}}
canvas.addEventListener('webglcontextlost',halt);addEventListener('blur',letGo);
canvas.addEventListener('webglcontextrestored',()=>{sun.shadow.map?.dispose();sun.shadow.map=null;relight();size()});
document.addEventListener('visibilitychange',()=>{S.pause(document.hidden);if(document.hidden)halt()});

// ---------- the loop ----------
let last=0,shown='',level=0,tock=0,wet=0;
const SP=new T.Vector3;
function sky(c,pm){dome.position.copy(c.position);far.position.copy(c.position);far.quaternion.copy(c.quaternion);far.updateMatrixWorld();if(pm){far.projectionMatrix.copy(pm);far.projectionMatrixInverse.copy(pm).invert()}else far.updateProjectionMatrix();R.render(back,far)}
function draw(dt=0){R.info.reset();cam.updateMatrixWorld();FUR.uF.value=state==='photo'?40:30;
 if(state!=='map'&&W){W.L.scatter.see(cam,sun);W.meadow?.see(cam,detail.grass)}
  wet+=dt;tock++;if(state!=='map'&&W?.water&&tock%detail.wet===detail.wet>>1){W.water.render(sim.p,R,sceneA,sky,cam,wet);wet=0}
 if(level>0)R.shadowMap.needsUpdate=tock%detail.shade===0;post.begin();sky(cam);R.clearDepth();R.render(state==='map'?mapS:sceneA,cam);
 SP.copy(U.uSunW.value).multiplyScalar(1000).add(cam.position).project(far);const f=V.copy(U.uSunW.value).dot(cam.getWorldDirection(V1)),o=max(0,max(abs(SP.x),abs(SP.y))-1);post.end(SP.set(SP.x*.5+.5,SP.y*.5+.5,f>0&&state!=='map'?clamp(f*1.4)*clamp(1-o*.8)*.85:0),state==='map'?null:cam)}
function tick(ms){requestAnimationFrame(tick);const real=(ms-last)/1000||.016;
 // the picture of a pause stands still, so it is drawn only now and then. A few milliseconds early is still on the beat of the screen
 const same=shown===state;if(state==='pause')gamepad();if(same&&real<(state==='pause'?.25:pace.least-.004))return;shown=state;const dt=min(.05,real);last=ms;if(state==='title'||window.__hold)return;frame(dt);
 if(same&&(state==='play'||state==='end'))pace.frame(real)}
addEventListener('resize',()=>shown='');
// what every level gives up. px: pixels for each point of the screen, fur: every which layer of it, reach: how far cloth moves, map: the sharpness of the
// shadows, grass: how much of it, shade and wet: the shadows and the mirror of the water are drawn anew once in so many pictures
const DETAIL=[{px:1.75,fur:1,reach:34,map:2048,grass:1,shade:1,wet:1},{px:1.4,fur:1,reach:30,map:2048,grass:1,shade:2,wet:1},{px:1.15,fur:2,reach:22,map:2048,grass:1,shade:2,wet:1},
 {px:1,fur:3,reach:16,map:1536,grass:.8,shade:2,wet:2},{px:1,fur:3,reach:12,map:1024,grass:.6,shade:2,wet:2},{px:1,fur:4,reach:8,map:1024,grass:.4,shade:2,wet:4}];
let detail=DETAIL[0];
// how far around the cat the sun throws shadows, and how far a shadow stands off what throws it: next to a small cat a wide gap would show
function shade(){const free=!!W?.free,h=shade.half=free?detail.map>1500?20:14:27,n=h/27*2048/detail.map*(free?.5:1),c=sun.shadow.camera;sun.shadow.normalBias=.04*n;sun.shadow.bias=-.0004*n;if(c.right!==h){Object.assign(c,{left:-h,right:h,top:h,bottom:-h});c.updateProjectionMatrix()}}
shade.half=27;
function quality(){detail=DETAIL[level];Cloth.most=level>2?.018:.05;post.on=level<2;post.smooth(level>3?2:4);ratio=min(devicePixelRatio||1,detail.px);cat?.detail(detail.fur);sun.shadow.autoUpdate=true;R.shadowMap.autoUpdate=level<1;const n=detail.map;shade();if(sun.shadow.mapSize.x!==n){sun.shadow.mapSize.set(n,n);sun.shadow.map?.dispose();sun.shadow.map=null}size()}
function frame(dt){gamepad();if(state!=='pause'&&state!=='photo'){time+=dt;U.uTime.value=time}
 if(state==='map')mapFrame(dt);else if(W){if(state==='play')play(dt*=lesson.step(dt,sim,sim.st==='ground'&&(!!sim.blocked||W.pilot.waiting)));if(state==='end')ending(dt);if(state==='photo')photoFrame();if(state==='out')place(dt);if(state==='play'||state==='end'||state==='out')animate(dt);if(state==='photo'){dust.step(0)}}if(!window.__nodraw)draw(dt)}
const chip=(()=>{const g=R.getContext(),e=g.getExtension('WEBGL_debug_renderer_info');return String(g.getParameter(e?e.UNMASKED_RENDERER_WEBGL:g.RENDERER))})();
if(save.pace!==2){save.pace=2;delete save.level} // slow phones could be left on full detail
const pace=new Pace(save.level??firstLevel(chip,navigator.hardwareConcurrency||8,navigator.maxTouchPoints>0),l=>{level=save.level=l;store();quality()});level=pace.level;if(level)quality();
// how fast it runs on this phone, to copy and send: nothing about whoever plays
R.info.autoReset=false;$('#speed').onclick=e=>{const b=e.currentTarget,i=R.info.render,t=`חתול ירושלמי, מקום ${lev}: ${pace.fps.toFixed(0)} תמונות בשנייה, ${pace.slow} איטיות מתוך ${pace.all}, פירוט ${level}, ${chip}, ${innerWidth}x${innerHeight}@${devicePixelRatio}, ${i.calls} ציורים, ${round(i.triangles/1e3)} אלף משולשים`;
 const say=b.textContent;(navigator.clipboard?.writeText(t)??Promise.reject()).then(()=>{b.textContent='הועתק, אפשר להדביק בהודעה';setTimeout(()=>b.textContent=say,2500)},()=>{b.textContent=t})};
Promise.all([loadProps(),loadModels(),loadPeople(),loadGazelles(),loadDogs(),loadCat(),loadCity(),loadPlace(first),loadSky(SK[first]||0)]).then(()=>{pomGeo=SCAN.pom;for(const k in SCAN){SCAN[k].keep=true;const n=SCAN[k].attributes.position.count;SCAN[k].setAttribute('color',new T.Float32BufferAttribute(new Float32Array(n*3).fill(1),3))}
 cat=makeCat({coat:0,layers:16});cat.detail(detail.fur);cape=new Cape(cat,clothMat(0xa81e26,0xd8a850));sceneA.add(mirrored(cat.g));cat.shells.forEach(q=>q.layers.disable(MIRROR));dove=new Dove;sceneA.add(mirrored(dove.body.g));window.__ready=1;if(!window.__stay)enter()}).catch(e=>{console.error(e);Loading.fail()});
requestAnimationFrame(tick);
window.__game={get lev(){return lev},post,enter,control,get cat(){return cat},env:()=>envRT,begin,frame,toMap,get sim(){return sim},get W(){return W},get pilot(){return W.pilot},get state(){return state},set state(v){state=v},input,save,view,cam,show,album,finish,photoMode,snap,R};
