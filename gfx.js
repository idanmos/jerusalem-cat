// Light, materials, wind, cloth, water, fire and the last touch on the picture.
import * as T from './three.js';
import {WIND} from './cat.js';
const {sin,cos,PI,min,max,hypot,floor,sqrt}=Math;
export const U={uSat:{value:1},uWaveC:{value:new T.Vector3},uWaveR:{value:-99},uTime:WIND.uT,uSunW:{value:new T.Vector3(0,.3,-1)},uGlow:{value:new T.Color(0xffb878)}};
const loader=new T.TextureLoader(),maps={};
export const tex=(n,srgb=true)=>maps[n]||(maps[n]=(()=>{const t=loader.load('a/'+n+'.webp');if(n==='props'||n[0]==='r')t.flipY=false;if(srgb)t.colorSpace=T.SRGBColorSpace;t.anisotropy=8;t.wrapS=t.wrapT=T.RepeatWrapping;return t})());
// soft noise, painted once into a small picture (one value in red, three layers together in green): a look into it costs far less than working it out for every point
const noise=(()=>{const n=512,cell=8,r=(()=>{let s=5;return()=>(s=s*16807%2147483647)/2147483647})(),d=new Uint8Array(n*n*2),even=[1,2,4].map(k=>{const m=n/cell*k;return{m,v:Float32Array.from({length:m*m},r)}});
 const at=({m,v},x,y)=>{const i=floor(x),j=floor(y);let f=x-i,g=y-j;f*=f*(3-2*f);g*=g*(3-2*g);const a=j%m*m,b=(j+1)%m*m,p=i%m,q=(i+1)%m;return(v[a+p]*(1-f)+v[a+q]*f)*(1-g)+(v[b+p]*(1-f)+v[b+q]*f)*g};
 for(let y=0;y<n;y++)for(let x=0;x<n;x++){const u=(x+.5)/cell,w=(y+.5)/cell,a=at(even[0],u,w),k=(y*n+x)*2;d[k]=a*255;d[k+1]=(a*.55+at(even[1],u*2,w*2)*.3+at(even[2],u*4,w*4)*.15)*255}
 const t=new T.DataTexture(d,n,n,T.RGFormat);t.wrapS=t.wrapT=T.RepeatWrapping;t.minFilter=T.LinearMipmapLinearFilter;t.magFilter=T.LinearFilter;t.generateMipmaps=true;t.anisotropy=4;t.needsUpdate=true;return t})();
export const NOISE=`uniform sampler2D uNoise;
float n21(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float vn(vec2 p){return texture2D(uNoise,p*.015625).r;}
float fbm(vec2 p){return texture2D(uNoise,p*.015625).g;}
`;
U.uNoise={value:noise};
// haze that glows towards the sun
export const HAZE=`#ifdef USE_FOG
 float hz=1.-exp(-pow(max(vFogDepth-fogNear,0.)/fogFar,1.15));float sc=pow(max(dot(normalize(vWP-cameraPosition),normalize(uSunW)),0.),5.);
 gl_FragColor.rgb=mix(gl_FragColor.rgb,fogColor+uGlow*sc*.16,hz*.97);
#endif`;
// kind: stone, plain, leaf, cloth, win, hero
// after dark the same materials get other shaders: lamps from a picture (see evening.js), and wet ground that mirrors them. By day none of it is there
U.uLit={value:.9};U.uLamps={value:null};U.uLampsAt={value:new T.Vector3};
let dark=false;
const lampLight=`{vec2 lq=(vWP.xz-uLampsAt.xy)*uLampsAt.z;vec3 wn=normalize((vec4(normal,0.)*viewMatrix).xyz);
 #define LAMP(q,y) lampAt(texture2D(uLamps,q),y)
 vec2 L=LAMP(lq,vWP.y);vec3 warm=L.x*vec3(1.,.56,.21)+L.y*vec3(1.,.66,.34);outgoingLight+=diffuseColor.rgb*warm*(.62+.38*wn.y);
 if(wet>.02){vec2 d=vWP.xz-cameraPosition.xz;float H=max(cameraPosition.y-vWP.y,.6),j=(vn(vWP.xz*3.1)-.5)*.5;vec3 V=normalize(cameraPosition-vWP);float f=mix(.08,.26,pool)+.74*pow(1.-max(V.y,0.),3.);vec3 r=mix(vec3(.10,.12,.21),vec3(.02,.03,.06),clamp(V.y*1.5,0.,1.))*pool*.2;
  for(int i=0;i<3;i++){float h=i==0?2.3:i==1?2.7:4.5;vec2 a=LAMP((vWP.xz+d*(h+j)/H-uLampsAt.xy)*uLampsAt.z,vWP.y);a*=mix(vec2(1.),a*1.7,pool);r+=i<2?vec3(1.,.55,.2)*a.x*a.x*1.6:vec3(1.,.66,.34)*a.y*a.y*1.1;}
  outgoingLight+=r*f*wet*5.;}}`;
export function nightfall(on,...roots){dark=on;for(const root of roots)root.traverse(o=>{for(const q of[].concat(o.material||[])){const m=q.twin?Object.getPrototypeOf(q):q;if(!m.patched||!!m.dayKey===on)continue;if(on){const key=m.dayKey=m.customProgramCacheKey;m.customProgramCacheKey=()=>key()+'dark'}else{m.customProgramCacheKey=m.dayKey;m.dayKey=null}m.needsUpdate=true}})}
function patch(m,kind,u=U){const prev=m.onBeforeCompile;m.patched=true;
 m.onBeforeCompile=(s,r)=>{prev?.call(m,s,r);Object.assign(s.uniforms,u,{uNoise:U.uNoise,uSunW:U.uSunW,uGlow:U.uGlow,uTime:U.uTime,uW:WIND.uW,uLamps:U.uLamps,uLampsAt:U.uLampsAt});
  s.vertexShader='varying vec3 vWP;uniform float uTime;uniform vec3 uW;\n'+s.vertexShader.replace('#include <begin_vertex>',`#include <begin_vertex>
   {vec3 wp=(modelMatrix*vec4(transformed,1.)).xyz;${kind==='leaf'?`float a=uTime*1.35+wp.x*.22+wp.z*.27,g=.55+.45*sin(uTime*.37+wp.x*.03);vec3 sw=vec3(sin(a)+.4*sin(a*2.7+wp.y*2.),.25*sin(a*1.9+wp.x),cos(a*.9)+.4*sin(a*3.1+wp.x*2.));float fl=sin(uTime*7.+dot(wp,vec3(5.,3.,4.)));transformed+=(sw*.055*g+vec3(fl,fl*.6,-fl)*.012*g);`:''}
   
#ifdef USE_INSTANCING
 vWP=(modelMatrix*instanceMatrix*vec4(transformed,1.)).xyz;
#else
 vWP=(modelMatrix*vec4(transformed,1.)).xyz;
#endif
}`);
  s.fragmentShader='varying vec3 vWP;uniform float uSat,uWaveR,uTime;uniform vec3 uWaveC,uSunW,uGlow;\n'+NOISE+s.fragmentShader
   .replace('#include <color_fragment>',`#include <color_fragment>
    float lit=clamp(uSat+1.-smoothstep(uWaveR-16.,uWaveR,distance(vWP.xz,uWaveC.xz)),0.,1.);
    ${kind==='stone'?`{vec2 q=vWP.xz+vWP.y*vec2(.31,.17);float big=fbm(q*.13),mid=fbm(q*.9+4.);float col=vWP.x+vWP.z;float streak=smoothstep(.45,.95,vn(vec2(col*2.6,vWP.y*.22)))*smoothstep(.3,.75,vn(vec2(col*.35,vWP.y*.5+9.)));
      float side=1.-smoothstep(.4,.8,abs(vNormal.y*0.+normalize(cross(dFdx(vWP),dFdy(vWP))).y));diffuseColor.rgb*=(.80+.34*big)*(.90+.18*mid);diffuseColor.rgb*=mix(vec3(1.),vec3(.66,.58,.50),streak*side*.62);diffuseColor.rgb=mix(diffuseColor.rgb,diffuseColor.rgb*vec3(1.05,.97,.86),smoothstep(.35,.75,fbm(q*.31+20.)));}`:''}
    ${kind==='hero'?'':`diffuseColor.rgb=mix(mix(vec3(dot(diffuseColor.rgb,vec3(.3,.59,.11))),diffuseColor.rgb,.5)*vec3(.88,.88,.98),diffuseColor.rgb,lit);`}`)
   .replace('#include <emissivemap_fragment>',kind==='win'?`#include <emissivemap_fragment>\n{float fk=.86+.14*sin(uTime*3.+vWP.x*1.7+vWP.z);totalEmissiveRadiance+=vec3(1.,.47,.13)*2.6*fk*smoothstep(.42,.95,lit);}`:'#include <emissivemap_fragment>')
   .replace('#include <opaque_fragment>',(kind==='leaf'||kind==='cloth'?`{vec3 V=normalize(vWP-cameraPosition);float back=pow(max(dot(V,normalize(uSunW)),0.),3.);outgoingLight+=diffuseColor.rgb*directionalLights[0].color*(${kind==='leaf'?'.05+back*.26':'.05+back*.22'});}\n`:'')+'#include <opaque_fragment>')
   .replace('#include <fog_fragment>',HAZE);
  if(dark)s.fragmentShader=s.fragmentShader.replace('void main() {',`uniform sampler2D uLamps;uniform vec3 uLampsAt;float wet=0.,pool=0.;
    vec2 lampAt(vec4 t,float y){vec2 h=t.yw*80.-40.;return t.xz*t.xz*4.*smoothstep(h+1.6,h+.2,vec2(y))*smoothstep(h-11.,h-3.,vec2(y));}
void main() {`).replace('#include <lights_physical_fragment>',`${kind==='stone'||kind==='plain'?`{float up=smoothstep(.95,.99,(vec4(nonPerturbedNormal,0.)*viewMatrix).y);pool=up*smoothstep(.5,.56,fbm(vWP.xz*.36));wet=max(up*.42,pool);normal=normalize(mix(normal,nonPerturbedNormal,wet*.92));roughnessFactor=mix(roughnessFactor,.1,wet);diffuseColor.rgb*=1.-.45*up-.47*pool;}`:''}
#include <lights_physical_fragment>`).replace('#include <opaque_fragment>',lampLight+(kind==='hero'?'outgoingLight+=diffuseColor.rgb*.34;':'')+'\n#include <opaque_fragment>')}; // what the player looks for shines a little by itself
 m.customProgramCacheKey=()=>kind+(m.normalMap?1:0);return m}
export const live=patch;
// a material that dresses both single things and things drawn many at once makes three.js look its shader up again at every change between them, many times a picture.
// So those drawn many at once get a twin: it answers with all the values of the first, also when they change later
const twin=new WeakMap;
export function twins(root){root.traverse(o=>{const m=o.material;if(!o.isInstancedMesh||!m||m.twin)return;const k=o.instanceColor?1:0,t=twin.get(m)||twin.set(m,[]).get(m);o.material=t[k]||=Object.assign(Object.create(m),{twin:true,_listeners:{}})})}
const std=(o,kind,u)=>patch(new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.9,metalness:0,envMapIntensity:.85,...o}),kind,u);
// clay tiles, painted once: round backs, dark gaps, each its own shade
const tileT=(()=>{const c=document.createElement('canvas');c.width=c.height=256;const g=c.getContext('2d'),n=4,m=4,w=256/n,h=256/m;for(let j=0;j<m;j++)for(let i=0;i<n;i++){const s=[0,14,-12,7,-18,10,-5,18][(i*3+j*5)%8],q=g.createLinearGradient(i*w,0,(i+1)*w,0),k=(r,G,b)=>`rgb(${r+s},${G+s*.6|0},${b+s*.4|0})`;q.addColorStop(0,k(70,30,22));q.addColorStop(.14,k(140,62,42));q.addColorStop(.42,k(212,112,78));q.addColorStop(.7,k(176,80,54));q.addColorStop(1,k(64,28,20));g.fillStyle=q;g.fillRect(i*w,j*h,w,h);g.fillStyle='rgba(30,10,6,.5)';g.beginPath();g.ellipse(i*w+w/2,j*h+h-2,w*.5,7,0,0,7);g.fill();g.fillStyle='rgba(255,210,170,.22)';g.fillRect(i*w+w*.3,j*h+6,w*.2,h-18)}const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.wrapS=t.wrapT=T.RepeatWrapping;t.anisotropy=8;return t})();
export function materials(u=U){const N=(n,k)=>({map:tex(n),normalMap:tex(n+'_n',false),normalScale:new T.Vector2(k,k)});
 return{flag:std({...N('pave',1.1),roughness:.9},'stone',u),block:std({...N('block',1.05),roughnessMap:tex('block_a',false),roughness:1,aoMap:null},'stone',u),ashlar:std({...N('ashlar',1.3),roughness:.88},'stone',u),plaster:std({...N('plaster',.75),roughness:.94},'stone',u),
  wood:std({...N('wood',1),roughness:.82},'plain',u),linen:std({...N('linen',.9),roughness:.95},'cloth',u),clay:std({normalMap:tex('plaster_n',false),normalScale:new T.Vector2(.35,.35),roughness:.68},'plain',u),plain:std({roughness:.8},'plain',u),bark:std({map:tex('dirt'),normalMap:tex('dirt_n',false),normalScale:new T.Vector2(1.6,1.6),roughness:.95},'plain',u),
  leaf:std({map:tex('leaves'),alphaTest:.42,alphaToCoverage:true,roughness:.62},'leaf',u),win:std({roughness:.5},'win',u),gold:std({metalness:.92,roughness:.27,envMapIntensity:1.6},'hero',u),bronze:std({metalness:.75,roughness:.42,envMapIntensity:1.3},'plain',u),
  tile:std({map:tileT,roughness:.86},'stone',u),glass:std({transparent:true,opacity:.15,roughness:.12,metalness:.1,envMapIntensity:1.5,depthWrite:false},'plain',u),paint:std({roughness:.24,metalness:.3,envMapIntensity:1.25},'plain',u),fruit2:std({roughness:.42,envMapIntensity:1},'plain',u),prop:std({map:tex('props'),roughness:.72},'plain',u),fruit:std({map:tex('props'),roughness:.34,envMapIntensity:1.2},'hero',u),rock:std({map:tex('rock_d'),normalMap:tex('rock_n',false),roughness:.92},'stone',u),ground:std({map:tex('dirt'),normalMap:tex('dirt_n',false),normalScale:new T.Vector2(1.2,1.2),roughness:1},'stone',u)}}
export const M=materials();
M.rail=patch(new T.MeshStandardMaterial({vertexColors:true,roughness:.35,metalness:.8,side:T.DoubleSide}),'plain');
// the hills beyond: soil, pines and pale quarters of the city, by height and slope
M.hill=patch((()=>{const m=new T.MeshStandardMaterial({vertexColors:true,roughness:1,side:T.DoubleSide,envMapIntensity:.7});m.onBeforeCompile=s=>{s.fragmentShader=s.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
 {vec2 q=vWP.xz;float a=fbm(q*.004),b=fbm(q*.021+5.),e=fbm(q*.09);diffuseColor.rgb=mix(vec3(.40,.35,.25),vec3(.55,.48,.36),b);diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.11,.14,.075),smoothstep(.44,.6,a*.6+b*.25+e*.22));diffuseColor.rgb*=.75+.5*e;}`)};return m})(),'plain');M.hill.customProgramCacheKey=()=>'hill';

// ---------- cloth: a net of points held by threads, moved by wind, weight and paws ----------
export class Cloth{
 // at(u,v) gives the resting place in the world, pins(i,j) tells which points are tied
 constructor(nx,ny,at,pins,mat,{stiff=5,wind=1,sag=1}={}){this.nx=nx;this.ny=ny;this.stiff=stiff;this.wind=wind;const n=(nx+1)*(ny+1);this.p=new Float32Array(n*3);this.o=new Float32Array(n*3);this.pin=new Uint8Array(n);this.c=[];const id=(i,j)=>j*(nx+1)+i,uv=[],ix=[];
  for(let j=0;j<=ny;j++)for(let i=0;i<=nx;i++){const q=at(i/nx,j/ny),k=id(i,j);this.p.set(q,k*3);this.pin[k]=pins(i,j)?1:0;uv.push(i/nx,j/ny)}this.o.set(this.p);this.rest=this.p.slice();
  const add=(a,b,s=1)=>{const d=hypot(this.p[a*3]-this.p[b*3],this.p[a*3+1]-this.p[b*3+1],this.p[a*3+2]-this.p[b*3+2])*s;this.c.push(a,b,d*sag)};
  for(let j=0;j<=ny;j++)for(let i=0;i<=nx;i++){if(i<nx)add(id(i,j),id(i+1,j));if(j<ny)add(id(i,j),id(i,j+1));if(i<nx&&j<ny){add(id(i,j),id(i+1,j+1));add(id(i+1,j),id(i,j+1));ix.push(id(i,j),id(i,j+1),id(i+1,j),id(i+1,j),id(i,j+1),id(i+1,j+1))}if(i<nx-1)add(id(i,j),id(i+2,j));if(j<ny-1)add(id(i,j),id(i,j+2))}
  this.g=new T.BufferGeometry;this.at_=new T.BufferAttribute(this.p,3);this.at_.setUsage(T.DynamicDrawUsage);this.g.setAttribute('position',this.at_);this.g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));this.g.setIndex(ix);this.g.computeVertexNormals();this.m=new T.Mesh(this.g,mat);this.m.castShadow=this.m.receiveShadow=true;this.g.computeBoundingSphere();this.g.boundingSphere.radius+=1.5;this.acc=0;this.seed=Math.random()*9}
 poke(x,y,z,r,fx,fy,fz){const p=this.p,o=this.o;for(let k=0;k<this.pin.length;k++){if(this.pin[k])continue;const d=hypot(p[k*3]-x,p[k*3+1]-y,p[k*3+2]-z);if(d<r){const w=(1-d/r);o[k*3]-=fx*w;o[k*3+1]-=fy*w;o[k*3+2]-=fz*w}}}
 // on a slow phone it does not try to catch up with the time that was lost: that would only cost more
 static most=.05;
 step(dt,t,ball){this.acc=min(Cloth.most,this.acc+dt);const h=1/60,p=this.p,o=this.o,N=this.pin.length;let did=false;while(this.acc>=h){this.acc-=h;did=true;const W=WIND.uW.value,g=.6+.6*sin(t*.7+this.seed)+.35*sin(t*2.3+this.seed*2);
   for(let k=0;k<N;k++){if(this.pin[k])continue;const a=k*3,x=p[a],y=p[a+1],z=p[a+2],f=(.7+.5*sin(t*3.1+x*1.3+y*2.1))*g*this.wind;p[a]+=(x-o[a])*.985+W.x*f*h*h*9;p[a+1]+=(y-o[a+1])*.985-9.8*h*h+f*h*h*1.2*sin(t*5+x*2);p[a+2]+=(z-o[a+2])*.985+W.z*f*h*h*9;o[a]=x;o[a+1]=y;o[a+2]=z;
    if(ball){const dx=p[a]-ball[0],dy=p[a+1]-ball[1],dz=p[a+2]-ball[2],d=hypot(dx,dy,dz);if(d<ball[3]&&d>1e-4){const q=(ball[3]-d)/d;p[a]+=dx*q;p[a+1]+=dy*q;p[a+2]+=dz*q}}}
   for(let it=0;it<this.stiff;it++)for(let i=0;i<this.c.length;i+=3){const a=this.c[i],b=this.c[i+1],A=a*3,B=b*3,dx=p[B]-p[A],dy=p[B+1]-p[A+1],dz=p[B+2]-p[A+2],d=hypot(dx,dy,dz)||1e-6,wa=this.pin[a]?0:1,wb=this.pin[b]?0:1,w=wa+wb;if(!w)continue;const q=(d-this.c[i+2])/d/w*.9;p[A]+=dx*q*wa;p[A+1]+=dy*q*wa;p[A+2]+=dz*q*wa;p[B]-=dx*q*wb;p[B+1]-=dy*q*wb;p[B+2]-=dz*q*wb}}
  if(did){this.at_.needsUpdate=true;this.g.computeVertexNormals()}}
}
const dye=new Map;
export function clothMat(a,b,n=0,w=1){const k=[a,b,n].join();if(dye.has(k))return dye.get(k); // woven linen with stripes and a worn hem
 const c=document.createElement('canvas');c.width=512;c.height=256;const g=c.getContext('2d'),hex=h=>'#'+h.toString(16).padStart(6,'0');g.fillStyle=hex(a);g.fillRect(0,0,512,256);if(n){g.fillStyle=hex(b);for(let i=0;i<n;i+=2)g.fillRect(i*512/n,0,512/n,256)}else{g.fillStyle=hex(b);for(const y of[14,26,226,238])g.fillRect(0,y,512,y%4?5:7)}
 const d=g.getImageData(0,0,512,256),q=d.data;for(let y=0;y<256;y++)for(let x=0;x<512;x++){const i=(y*512+x)*4,v=.9+.1*sin(x*1.57)*sin(y*1.57)+(Math.random()-.5)*.1+.05*sin(x*.021+y*.034)+.04*sin(x*.11-y*.05);for(let j=0;j<3;j++)q[i+j]*=v}g.putImageData(d,0,0);
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.wrapS=t.wrapT=T.RepeatWrapping;t.anisotropy=8;const nm=tex('linen_n',false).clone();nm.repeat.set(5*w,4);const m=patch(new T.MeshStandardMaterial({map:t,normalMap:nm,normalScale:new T.Vector2(.8,.8),roughness:.92,side:T.DoubleSide,envMapIntensity:.8}),'cloth');dye.set(k,m);return m}

// ---------- fire of an oil lamp ----------
export const flameMat=new T.ShaderMaterial({uniforms:{uTime:U.uTime,uNoise:U.uNoise},transparent:true,depthWrite:false,blending:T.AdditiveBlending,vertexShader:`attribute vec4 at;varying vec2 q;varying float s;void main(){q=uv;s=at.w;vec4 c=viewMatrix*modelMatrix*vec4(at.xyz,1.);float on=step(0.,at.w);c.xy+=(uv-vec2(.5,.12))*vec2(.42,.78)*on;gl_Position=projectionMatrix*c;}`,
 fragmentShader:NOISE+`uniform float uTime;varying vec2 q;varying float s;void main(){float t=uTime*1.9+s*17.;vec2 p=q;p.x+=(vn(vec2(p.y*3.-t*1.6,s*9.))-.5)*.34*p.y+(vn(vec2(p.y*7.-t*3.1,s*5.))-.5)*.12*p.y;float y=p.y;float w=.2*smoothstep(0.,.18,y)*pow(max(1.-y,0.),.72)*(.9+.2*vn(vec2(t,s)));float d=abs(p.x-.5)/max(w,.001);float f=smoothstep(1.,.25,d)*smoothstep(1.,.8,y)*smoothstep(0.,.05,y);vec3 c=mix(vec3(1.,.28,.04),vec3(1.,.86,.5),smoothstep(.95,.1,d)*smoothstep(1.,.15,y));c=mix(c,vec3(.25,.4,1.),smoothstep(.16,.02,y)*.5);gl_FragColor=vec4(c*f*3.4,f);}`});

// ---------- water: reflects the real roofs, trees and sky ----------
// what the water mirrors: the large things, on a layer of their own
export const MIRROR=1,mirrored=o=>{o.traverse(q=>q.layers.enable(MIRROR));return o};
export class Water{
 constructor(y,size){this.y=y;const s=512;this.rt=new T.WebGLRenderTarget(s,s,{type:T.HalfFloatType});this.cam=new T.PerspectiveCamera;this.cam.layers.set(MIRROR);this.tm=new T.Matrix4;
  const n=256,d=new Uint8Array(n*n*4),h=new Float32Array(n*n);const wv=[];for(let i=0;i<46;i++){const a=i*2.4,k=2+Math.floor(i*.6);wv.push([Math.round(cos(a)*k),Math.round(sin(a)*k),Math.random()*6.28,1/(k+2)])}for(let y=0;y<n;y++)for(let x=0;x<n;x++){let v=0;for(const[a,b,p,m]of wv)v+=(1-Math.abs(sin((a*x+b*y)/n*PI+p)))*m*.6+sin((a*x+b*y)/n*2*PI+p)*m;h[y*n+x]=v}
  for(let y=0;y<n;y++)for(let x=0;x<n;x++){const i=(y*n+x)*4,dx=h[y*n+(x+1)%n]-h[y*n+(x+n-1)%n],dy=h[((y+1)%n)*n+x]-h[((y+n-1)%n)*n+x],l=hypot(dx*1.7,dy*1.7,1);d[i]=128-dx*1.7/l*127;d[i+1]=128-dy*1.7/l*127;d[i+2]=255/l;d[i+3]=255}
  const nt=new T.DataTexture(d,n,n);nt.wrapS=nt.wrapT=T.RepeatWrapping;nt.minFilter=T.LinearMipmapLinearFilter;nt.magFilter=T.LinearFilter;nt.generateMipmaps=true;nt.anisotropy=8;nt.needsUpdate=true;
  this.rip=Array.from({length:6},()=>new T.Vector4(0,0,-1,0));
  this.mat=new T.ShaderMaterial({uniforms:{uTime:U.uTime,uNoise:U.uNoise,nt:{value:nt},rt:{value:this.rt.texture},tm:{value:this.tm},uSunW:U.uSunW,uGlow:U.uGlow,fc:{value:new T.Color},sc:{value:new T.Color(0xffd9a0)},rip:{value:this.rip}},vertexShader:'uniform mat4 tm;varying vec3 w;varying vec4 r;varying float f;void main(){vec4 q=modelMatrix*vec4(position,1.);w=q.xyz;r=tm*q;vec4 v=viewMatrix*q;f=-v.z;gl_Position=projectionMatrix*v;}',
   fragmentShader:NOISE+`uniform float uTime;uniform sampler2D nt,rt;uniform vec3 uSunW,uGlow,fc,sc;uniform vec4 rip[6];varying vec3 w;varying vec4 r;varying float f;
   void main(){vec2 p=w.xz;float t=uTime;vec3 n=(texture2D(nt,p*.055+vec2(t*.012,t*.009)).xyz+texture2D(nt,p.yx*.12-vec2(t*.021,-t*.013)).xyz+texture2D(nt,p*.33+vec2(-t*.03,t*.041)).xyz*.7)/1.35-1.;n.xy*=1./(1.+f*.03);
    for(int i=0;i<6;i++){vec4 q=rip[i];if(q.z>=0.){vec2 d=p-q.xy;float l=length(d),a=exp(-pow((l-q.z*2.6)*2.6,2.))*exp(-q.z*1.3)*q.w;n.xy+=normalize(d+1e-4)*sin((l-q.z*2.6)*11.)*a*1.4;}}
    vec3 N=normalize(vec3(n.x*.55,1.,n.y*.55)),V=normalize(cameraPosition-w);float fr=.03+.97*pow(1.-max(dot(N,V),0.),5.);vec2 uv=r.xy/r.w+N.xz*vec2(.075,.11);vec3 ref=texture2D(rt,uv).rgb;
    float dep=fbm(p*.11);vec3 deep=mix(vec3(.012,.075,.075),vec3(.05,.19,.165),dep)+vec3(.05,.06,.035)*pow(max(dot(normalize(vec3(uSunW.x,0.,uSunW.z)),-normalize(vec3(V.x,0.,V.z))),0.),2.);float cau=pow(max(vn(p*1.3+n.xy*2.+t*.2)*vn(p*1.7-t*.23+4.),0.),2.);deep+=vec3(.16,.2,.12)*cau*smoothstep(30.,4.,f);
    vec3 H=normalize(V+normalize(uSunW+vec3(0.,.05,0.)));float sp=pow(max(dot(normalize(vec3(n.x*.9,1.,n.y*.9)),H),0.),420.)*7.+pow(max(dot(N,H),0.),60.)*.35;vec3 c=mix(deep,ref,clamp(fr*1.25+.06,0.,1.))+sc*sp;
    float hz=clamp((f-60.)/220.,0.,1.);c=mix(c,fc,1.-exp(-hz*2.6));gl_FragColor=vec4(c,1.);}`})}
 ripple(x,z,a=1){const q=this.rip.reduce((m,r)=>r.z<0||m.z>=0&&r.z>m.z?r:m);q.set(x,z,0,a)}
 render(R,scene,back,cam,dt){for(const q of this.rip)if(q.z>=0&&(q.z+=dt)>4)q.z=-1;const c=this.cam,d=new T.Vector3;c.fov=cam.fov;c.aspect=cam.aspect;c.near=cam.near;c.far=cam.far;c.position.copy(cam.position);c.position.y=2*this.y-c.position.y;cam.getWorldDirection(d);d.y*=-1;c.up.set(0,-1,0);c.lookAt(d.add(c.position));c.updateMatrixWorld();c.projectionMatrix.copy(cam.projectionMatrix);
  this.tm.set(.5,0,0,.5,0,.5,0,.5,0,0,.5,.5,0,0,0,1).multiply(c.projectionMatrix).multiply(c.matrixWorldInverse);
  const pl=new T.Plane(new T.Vector3(0,1,0),-this.y-.02).applyMatrix4(c.matrixWorldInverse),cp=new T.Vector4(pl.normal.x,pl.normal.y,pl.normal.z,pl.constant),P=c.projectionMatrix,e=P.elements,q=new T.Vector4((Math.sign(cp.x)+e[8])/e[0],(Math.sign(cp.y)+e[9])/e[5],-1,(1+e[10])/e[14]),pb=P.clone();cp.multiplyScalar(2/cp.dot(q));e[2]=cp.x;e[6]=cp.y;e[10]=cp.z+1;e[14]=cp.w;c.projectionMatrixInverse.copy(P).invert();
  const sh=R.shadowMap.autoUpdate,nu=R.shadowMap.needsUpdate;R.shadowMap.autoUpdate=false;R.shadowMap.needsUpdate=false;const old=R.getRenderTarget();R.setRenderTarget(this.rt);R.clear();back(c,pb);R.clearDepth();R.render(scene,c);R.setRenderTarget(old);R.shadowMap.autoUpdate=sh;R.shadowMap.needsUpdate=nu}
}

// ---------- the last touch: glow, sun rays, tone and grade ----------
export class Post{
 constructor(R){this.R=R;this.q=new T.Mesh(new T.PlaneGeometry(2,2));this.q.frustumCulled=false;this.s=new T.Scene;this.s.add(this.q);this.c=new T.OrthographicCamera(-1,1,1,-1,0,1);const o={type:T.UnsignedByteType,depthBuffer:false},D='vec3 dec(vec4 q){return q.rgb*q.rgb*4.;}vec4 enc(vec3 c){return vec4(sqrt(clamp(c,0.,4.)*.25),1.);}';this.rt=new T.WebGLRenderTarget(8,8,{type:T.HalfFloatType,samples:4});this.rt.depthTexture=new T.DepthTexture(8,8,T.UnsignedIntType);this.ao=new T.WebGLRenderTarget(8,8,o);this.on=true;this.b=[0,1,2,3].map(()=>new T.WebGLRenderTarget(8,8,o));
  const V='varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}',S=(u,f)=>new T.ShaderMaterial({uniforms:u,vertexShader:V,fragmentShader:'varying vec2 v;'+D+f,depthTest:false,depthWrite:false});
  this.br=S({t:{value:null},p:{value:new T.Vector2}},'uniform sampler2D t;uniform vec2 p;void main(){vec3 c=vec3(0.);for(int i=0;i<4;i++){vec3 a=texture2D(t,v+p*(vec2(i%2,i/2)*2.-1.)).rgb;if(!(a.r+a.g+a.b<1e4))a=vec3(0.);c+=clamp(a,0.,6.);}c*=.25;float l=max(c.r,max(c.g,c.b));gl_FragColor=enc(c*smoothstep(.72,1.5,l));}');
  this.bl=S({t:{value:null},p:{value:new T.Vector2}},'uniform sampler2D t;uniform vec2 p;void main(){vec3 c=dec(texture2D(t,v))*.227;c+=(dec(texture2D(t,v+p*1.385))+dec(texture2D(t,v-p*1.385)))*.316;c+=(dec(texture2D(t,v+p*3.231))+dec(texture2D(t,v-p*3.231)))*.0703;gl_FragColor=enc(c);}');
  this.ry=S({t:{value:null},s:{value:new T.Vector3}},'uniform sampler2D t;uniform vec3 s;void main(){vec2 d=(s.xy-v)/14.;vec3 c=vec3(0.);float w=1.,k=0.;vec2 q=v+d*fract(sin(dot(gl_FragCoord.xy,vec2(12.9,78.2)))*43758.5);for(int i=0;i<13;i++){vec2 e=clamp(q,0.,1.);c+=min(dec(texture2D(t,e)),vec3(1.4))*w;k+=w;w*=.93;q+=d;}gl_FragColor=enc(c/k*s.z);}');
  // soft shade where things meet. `reach`: how far close by, for a cat that is small
  this.oc=S({reach:{value:1},d:{value:null},p:{value:new T.Vector2},n:{value:new T.Vector2},f:{value:new T.Vector2}},`uniform sampler2D d;uniform vec2 p,n,f;uniform float reach;float Z(vec2 u){float z=texture2D(d,u).r;return n.x*n.y/(n.y-z*(n.y-n.x));}vec3 P(vec2 u){u=(floor(u/p)+.5)*p;float z=Z(u);return vec3((u*2.-1.)*f*z,z);}
   void main(){vec2 v=v-p*.25;vec3 o=P(v);if(o.z>110.){gl_FragColor=vec4(1.);return;}vec3 a=P(v+vec2(p.x,0.))-o,b=o-P(v-vec2(p.x,0.)),c=P(v+vec2(0.,p.y))-o,e=o-P(v-vec2(0.,p.y));vec3 N=normalize(cross(abs(a.z)<abs(b.z)?a:b,abs(c.z)<abs(e.z)?c:e));if(N.z>0.)N=-N;
    float m=mix(reach,1.,smoothstep(3.,12.,o.z)),r=fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))))*6.283,s=0.;for(int i=0;i<10;i++){float k=(float(i)+.6)/10.,g=r+float(i)*2.4;vec2 h=vec2(cos(g),sin(g))*k*1.05*m/(f*o.z*2.);h=clamp(h,vec2(-.12),vec2(.12));vec3 q=P(v+h)-o;float l=length(q)+1e-4;s+=max(dot(q,N)/l-.12,0.)*smoothstep(1.9*m,.5*m,l);}
    gl_FragColor=vec4(vec3(1.-min(.85,s/10.*3.)*smoothstep(110.,60.,o.z)),1.);}`);
  this.fi=S({ao:{value:null},t:{value:null},b1:{value:null},b2:{value:null},r:{value:null},k:{value:1},tm:U.uTime,asp:{value:1}},`uniform sampler2D ao,t,b1,b2,r;uniform float k,tm,asp;vec3 tone(vec3 c){float x=max(c.r,max(c.g,c.b));float s=.72;if(x<s)return c;float d=1.-s,n=1.-d*d/(x+d-s);c*=n/x;float g=1.-1./(.18*(x-n)+1.);return mix(c,vec3(n),g);}
   void main(){vec3 c=max(texture2D(t,v).rgb,0.);{vec2 u=1.1/vec2(textureSize(ao,0));float o=(texture2D(ao,v+u).r+texture2D(ao,v-u).r+texture2D(ao,v+vec2(u.x,-u.y)).r+texture2D(ao,v+vec2(-u.x,u.y)).r)*.25;c*=mix(vec3(o),vec3(1.),smoothstep(.9,2.5,max(c.r,max(c.g,c.b)))*.6)*mix(vec3(1.),vec3(1.06,1.,.95),1.-o);}vec2 e2=.6/vec2(textureSize(b2,0));vec3 wide=(dec(texture2D(b2,v+e2))+dec(texture2D(b2,v-e2))+dec(texture2D(b2,v+vec2(e2.x,-e2.y)))+dec(texture2D(b2,v+vec2(-e2.x,e2.y))))*.25;c+=dec(texture2D(b1,v))*.16+wide*.2+dec(texture2D(r,v))*.3;c*=k;c=tone(c);c=mix(vec3(dot(c,vec3(.25,.6,.15))),c,1.1);c=pow(max(c,0.),vec3(.985,1.,1.03));vec3 e=mix(12.92*c,1.055*pow(max(c,1e-5),vec3(.41666))-.055,step(.0031308,c));e=mix(e,e*e*(3.-2.*e),.34);vec2 q=(v-.5)*vec2(min(asp,1.)+.15,1.);e*=1.-.24*smoothstep(.28,.85,length(q));e+=(fract(sin(dot(gl_FragCoord.xy+fract(tm)*61.,vec2(12.9898,78.233)))*43758.5453)-.5)*.014;gl_FragColor=vec4(e,1.);}`);
 }
 // how many times each pixel is looked at, for smooth edges. Every one of them costs a weak phone memory traffic
 smooth(n){if(this.rt.samples===n)return;this.rt.dispose();this.rt.samples=n}
 size(w,h){this.w=w;this.h=h;this.rt.setSize(w,h);this.ao.setSize(w>>1||1,h>>1||1);const q=(w/4)|0,e=(h/4)|0;this.b[0].setSize(q,e);this.b[1].setSize(q,e);this.b[2].setSize((w/12)|0||1,(h/12)|0||1);this.b[3].setSize((w/12)|0||1,(h/12)|0||1)}
 pass(m,to){this.q.material=m;this.R.setRenderTarget(to);this.R.render(this.s,this.c)}
 begin(){this.R.setRenderTarget(this.rt);this.R.clear()}
 end(sun,cam){this.R.setRenderTarget(this.ao);if(this.on&&cam){const o=this.oc.uniforms,k=Math.tan(cam.fov*PI/360);o.d.value=this.rt.depthTexture;o.p.value.set(1/this.w,1/this.h);o.n.value.set(cam.near,cam.far);o.f.value.set(k*cam.aspect,k);this.pass(this.oc,this.ao)}else{const c=this.R.getClearColor(new T.Color),a=this.R.getClearAlpha();this.R.setClearColor(0xffffff,1);this.R.clear();this.R.setClearColor(c,a)}
  const[a,b,c,d]=this.b,br=this.br.uniforms,bl=this.bl.uniforms;br.t.value=this.rt.texture;br.p.value.set(1/this.w,1/this.h);this.pass(this.br,a);const blur=(x,y,k)=>{bl.t.value=x.texture;bl.p.value.set(k/x.width,0);this.pass(this.bl,y);bl.t.value=y.texture;bl.p.value.set(0,k/y.height);this.pass(this.bl,x)};
  blur(a,b,1);bl.t.value=a.texture;bl.p.value.set(1/a.width,0);this.pass(this.bl,c);blur(c,d,1);blur(c,d,2.1);this.ry.uniforms.t.value=c.texture;this.ry.uniforms.s.value.copy(sun);this.pass(this.ry,b);
  const f=this.fi.uniforms;f.ao.value=this.ao.texture;f.t.value=this.rt.texture;f.b1.value=a.texture;f.b2.value=c.texture;f.r.value=b.texture;f.asp.value=this.w/this.h;this.pass(this.fi,null)}
}
