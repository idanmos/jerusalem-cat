// Turns the faces of the original builders into three.js geometry, and lays out the seven neighbourhoods.
import * as T from './three.js';
import * as K from './kit.js';
import {U,M,materials} from './gfx.js';
import {bin} from './cat.js';
import * as Shuk from './shuk.js';
import {Obstacles} from './obstacles.js';
import {course} from './course.js';
import {SKINS,paths} from './nature.js';
import {parkWays} from './park.js';
import {rides} from './trains.js';
import {CITY,Ground,streetAt} from './city.js';
import {Scatter} from './scatter.js';
import {wander} from './wander.js';
export {U,M,materials};

const {sin,cos,PI,abs,min,max,hypot,floor,sqrt}=Math;
export const clamp=(v,a=0,b=1)=>v<a?a:v>b?b:v, lerp=(a,b,t)=>a+(b-a)*t, smooth=t=>t*t*(3-2*t);
export function rng(s){return()=>{s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}

const groupOf=t=>t===2?'block':t===3||t===1?'ashlar':t===4?'plaster':t===5?'wood':t===6||t===21||t===22||t===31?'linen':t===16||t===14?'win':t===24?'leaf':t===9?'gold':t===28||t===8?'bark':t===26||t===10?'clay':t===29?'bronze':t===101?'prop':t===102?'rock':t===103?'fruit':t===104?'ground':t===105?'glass':t===107?'flag':t===106?'tile':'plain';
const metres={block:3,ashlar:2.9,flag:1.5,paving:3,wood:1.7,linen:1.1,plaster:2.6,plain:1,leaf:1,win:1,gold:1,ground:4,clay:.5,bark:1.1,bronze:1,prop:1,rock:1,fruit:1,glass:1,paint:1,fruit2:1,tile:1};

// ---------- a bin of triangles per material ----------
const col3=(h,k=1)=>{const f=c=>{c=min(1,c/255*k);return c<.04045?c/12.92:((c+.055)/1.055)**2.4};return[f(h>>16),f(h>>8&255),f(h&255)]};
export class Bins{
 // with a `scatter`, whole models are not copied into the bins but drawn from there
 constructor(scatter){this.g={};this.scatter=scatter}
 bin(n){return this.g[n]||(this.g[n]={p:[],n:[],c:[],u:[],i:[]})}
 add(faces,x=0,y=0,z=0,yaw=0,s=1,tint=null){
  const C=cos(yaw)*s,S=sin(yaw)*s,cs=cos(yaw),sn=sin(yaw),off=(x*.37+z*.61)%1;
  for(const [a,b,c,d,col,t,ao,nor] of faces){
   let nx,ny,nz;{const i=b[0]-a[0],j=b[1]-a[1],k=b[2]-a[2],u=c[0]-a[0],v=c[1]-a[1],w=c[2]-a[2];nx=j*w-k*v;ny=k*u-i*w;nz=i*v-j*u;const l=hypot(nx,ny,nz)||1;nx/=l;ny/=l;nz/=l}
   let n=groupOf(t);if(nor&&(n==='leaf'||nx*nor[0]+ny*nor[1]+nz*nor[2]>0))[nx,ny,nz]=nor;
   const up=abs(ny)>.68,side=abs(nx)>abs(nz);if(up&&(n==='block'||n==='ashlar'))n='plaster';
   const o=this.bin(n),m=1/metres[n]*s,k=col3(tint??col);
   const put=p=>{const [X,Y,Z]=p,q=(p[3]??1)*ao;o.p.push(x+X*C+Z*S,y+Y*s,z-X*S+Z*C);o.n.push(nx*cs+nz*sn,ny,-nx*sn+nz*cs);const e=n==='leaf'?q:.4+.6*min(1,q);o.c.push(k[0]*e,k[1]*e,k[2]*e);
    if(p[4]!=null&&(n==='leaf'||t>100))o.u.push(p[4],p[5]);else o.u.push((!up&&side?Z:X)*m+off,(up?Z:Y)*m)};
   const f=o.p.length/3;put(a);put(b);put(c);o.i.push(f,f+1,f+2);if(d){put(d);o.i.push(f,f+2,f+3)}}
  return this}
 geo(three,m4,col,n='plain'){ // a three.js shape into the same bins
  const g=three.clone().applyMatrix4(m4),o=this.bin(n),f=o.p.length/3,p=g.attributes.position.array,q=g.attributes.normal.array,k=col3(col),shade=three.attributes.shade?.array;
  if(g.index)for(const i of g.index.array)o.i.push(f+i);else for(let i=0;i<p.length/3;i++)o.i.push(f+i);for(let i=0;i<p.length;i++){o.p.push(p[i]);o.n.push(q[i])}
  // walls of a box carry the picture along the wall, whichever way the box is turned, towers all around; other round shapes get it slantwise
  const flat=three.type==='BoxGeometry'||three.type==='ExtrudeGeometry',tower=three.type==='CylinderGeometry'&&three.attributes.uv.array,round=tower&&2*PI*Math.max(three.parameters.radiusTop,three.parameters.radiusBottom);
  for(let i=0;i<p.length;i+=3){const[x,y,z]=[p[i],p[i+1],p[i+2]],wall=flat&&abs(q[i+1])<.68;o.c.push(...(shade?k.map(v=>v*shade[i/3]):k));
   if(tower&&abs(q[i+1])<.68)o.u.push(tower[i/3*2]*round*.38,y*.38);else if(wall)o.u.push((x*q[i+2]-z*q[i])*.38,y*.38);else if(flat)o.u.push(x*.38,z*.38);else o.u.push((x+y*.6)*.38,(z+y*.6)*.38)}return this}
 mesh(mats=M,shadow=true){const g=new T.Group;for(const n in this.g){const o=this.g[n];if(!o.i.length)continue;const b=new T.BufferGeometry;
   b.setAttribute('position',new T.Float32BufferAttribute(o.p,3));b.setAttribute('normal',new T.Float32BufferAttribute(o.n,3));b.setAttribute('color',new T.Float32BufferAttribute(o.c,3));b.setAttribute('uv',new T.Float32BufferAttribute(o.u,2));b.setIndex(o.i);
   const m=new T.Mesh(b,mats[n]);m.castShadow=shadow&&n!=='glass';if(n==='glass')m.renderOrder=2;m.receiveShadow=true;g.add(m)}return g}
}
const cache=new Map();
const kit=(key,fn,seed=1)=>{const k=key+seed;if(!cache.has(k))cache.set(k,K.collect(fn,seed));return cache.get(k)};
// scanned things: indexed meshes turned into faces, so that they join the same bins
export const SCAN={};
export async function loadProps(){const b=await bin('props'),h=new DataView(b).getUint32(0,true),m=JSON.parse(new TextDecoder().decode(new Uint8Array(b,4,h))),o=4+h,A=(C,[f,n])=>new C(b.slice(o+f,o+f+n*C.BYTES_PER_ELEMENT));
 for(const k in m){const q=m[k],s=q.s||1,g=new T.BufferGeometry;g.setAttribute('position',new T.BufferAttribute(Float32Array.from(A(Int16Array,q.p),v=>v/8000*s),3));g.setAttribute('normal',new T.BufferAttribute(Float32Array.from(A(Int8Array,q.n),v=>v/127),3));g.setAttribute('uv',new T.BufferAttribute(Float32Array.from(A(Uint16Array,q.uv),v=>v/65535),2));g.setIndex(new T.BufferAttribute(A(Uint16Array,q.i),1));SCAN[k]=g}}
Bins.prototype.scan=function(key,x,y,z,yaw=0,s=1,tint=0xffffff,rx=0,sy=1){const g=SCAN[key],n=key[0]==='r'&&key!=='rock7'?'rock':key==='pom'||key==='apple'?'fruit':'prop',o=this.bin(n),P=g.attributes.position,N=g.attributes.normal,W=g.attributes.uv,I=g.index,m=new T.Matrix4().compose(new T.Vector3(x,y,z),new T.Quaternion().setFromEuler(new T.Euler(rx,yaw,0,'YXZ')),new T.Vector3(s,s*sy,s)),nm=new T.Matrix3().getNormalMatrix(m),v=new T.Vector3,c=col3(tint);if(this.scatter){this.scatter.put(key,[[g,n]],m,tint);return this}
 const f=o.p.length/3;for(const i of I.array)o.i.push(f+i);for(let j=0;j<P.count;j++){v.fromBufferAttribute(P,j).applyMatrix4(m);o.p.push(v.x,v.y,v.z);v.fromBufferAttribute(N,j).applyMatrix3(nm).normalize();o.n.push(v.x,v.y,v.z);o.c.push(...c);o.u.push(W.getX(j),W.getY(j))}return this};
// things modelled in Blender: rounded edges, and soft shade baked into their points
export const MODEL={};
// a file of models from Blender: {name: {material: geometry}}
export function readModels(b){const out={},h=new DataView(b).getUint32(0),m=JSON.parse(new TextDecoder().decode(new Uint8Array(b,4,h))),o=4+h,A=(C,[f,n])=>new C(b.slice(o+f,o+f+n*C.BYTES_PER_ELEMENT));
 for(const k in m)for(const t in m[k]){const q=m[k][t],g=new T.BufferGeometry,F=(n,a,d)=>g.setAttribute(n,new T.BufferAttribute(a,d)),p=Float32Array.from(A(Int16Array,q.p),v=>v/8000);F('position',p,3);F('normal',Float32Array.from(A(Int8Array,q.n),v=>v/127),3);F('color',Float32Array.from(A(Uint8Array,q.c),v=>(v/255)**2),3);F('uv',new Float32Array(p.length/3*2),2);g.setIndex(new T.BufferAttribute(A(Uint16Array,q.i),1));g.keep=true;(out[k]||(out[k]={}))[t]=g}return out}
export async function loadModels(){Object.assign(MODEL,readModels(await bin('models')))}
const whole={}; // a model as [[geometry, material name]], with the same texture places the bins give it
const partsOf=key=>whole[key]||=Object.entries(MODEL[key]).map(([t,q])=>{const g=q.clone(),P=q.attributes.position,uv=new Float32Array(P.count*2);for(let i=0;i<P.count;i++){uv[i*2]=(P.getX(i)+P.getY(i)*.6)*.8;uv[i*2+1]=(P.getZ(i)+P.getY(i)*.6)*.8}g.setAttribute('uv',new T.BufferAttribute(uv,2));g.keep=true;return[g,t]});
Bins.prototype.model=function(key,x,y,z,yaw=0,s=1){if(this.scatter){this.scatter.put(key,partsOf(key),new T.Matrix4().makeRotationY(yaw).scale(new T.Vector3(s,s,s)).setPosition(x,y,z),0xffffff);return this}const C=cos(yaw),S=sin(yaw);for(const t in MODEL[key]){const g=MODEL[key][t],o=this.bin(t),P=g.attributes.position.array,N=g.attributes.normal.array,K=g.attributes.color.array,f=o.p.length/3;for(const i of g.index.array)o.i.push(f+i);for(let a=0;a<P.length;a+=3){const X=P[a]*s,Y=P[a+1]*s,Z=P[a+2]*s;o.p.push(x+X*C+Z*S,y+Y,z-X*S+Z*C);o.n.push(N[a]*C+N[a+2]*S,N[a+1],-N[a]*S+N[a+2]*C);o.c.push(K[a],K[a+1],K[a+2]);o.u.push((X+Y*.6)*.8,(Z+Y*.6)*.8)}}return this};
// a tree: the wood of the first game's trees under sprays of real leaves
const spray=(R,out,c,mid,size,row,ao)=>{const d=[c[0]-mid[0],(c[1]-mid[1])*1.2+.25,c[2]-mid[2]],l=hypot(...d)||1,n=d.map(v=>v/l),a=R()*6.28,t=[n[0]+(R()-.5)*1.3,n[1]*.5+(R()-.5)*1.1,n[2]+(R()-.5)*1.3],L=hypot(...t)||1,f=t.map(v=>v/L);let u=[f[2],0,-f[0]];const ul=hypot(...u)||1;u=u.map(v=>v/ul);const v=[f[1]*u[2]-f[2]*u[1],f[2]*u[0]-f[0]*u[2],f[0]*u[1]-f[1]*u[0]],C=cos(a),S=sin(a),k=floor(R()*(row?3:4)),q=(i,j)=>[0,1,2].map(e=>c[e]+((i*C-j*S)*u[e]+(i*S+j*C)*v[e])*size/2).concat([ao,(k+.5+i*.37)/4,1-(row+.5+j*.37)/2]);
 out.push([q(-1,-1),q(1,-1),q(1,1),q(-1,1),row?0xc9d2ac:0xcfd2b4,24,1,n])};
// a date palm: a rough straight trunk under a crown of bent, folded leaves
function palm(seed,h,full){const R=rng(seed*31+5),out=[],N=full?8:5,r=y=>.27-.07*y/h,at=(a,y)=>[cos(a)*r(y),y,sin(a)*r(y)],top=h*.72;
 for(let i=0;i<N;i++){const a=i/N*2*PI,b=(i+1)/N*2*PI;out.push([at(b,0),at(a,0),at(a,top),at(b,top),0x8c8474,28,1])}
 const L=full?46:18,S=full?5:3;for(let i=0;i<L;i++){const a=i*2.4+R()*.4,rise=1.25-1.7*i/L,long=h*(.36+.06*R()),f=[cos(a),sin(a)],w=t=>(.05+.3*Math.sin(PI*min(1,.12+t*.9)))*h/9,p=(t,s)=>{const y=top+(rise*t-1.25*t*t)*long*.8,d=long*t*(1-.12*t);return[f[0]*d-f[1]*s*w(t),y-abs(s)*w(t)*.55,f[1]*d+f[0]*s*w(t)]},col=[0x5f7348,0x6d7f4e,0x7f8a58][i%3];
  for(let j=0;j<S;j++)for(const s of[-1,1]){const q=[p(j/S,0),p((j+1)/S,0),p((j+1)/S,s),p(j/S,s)];out.push([...q,col,0,1],[...q.slice().reverse(),col,0,.8])}}
 return out}
function tree(kind,seed,h,full){if(kind==='palm')return palm(seed,h,full);const R=rng(seed*77+3),out=[],W=K.collect(()=>kind==='olive'?K.heritageOlive(0,0,h):K.cityTree(0,0,h,kind==='cypress'?1:2),seed),mean=q=>[0,1,2].map(i=>(q[0][i]+q[2][i])/2);
 for(const q of W)if(q[5]===28)out.push([...q.slice(0,4),kind==='olive'?0xb9a184:0xa58768,28,q[6],q[7]]);
 if(kind==='cypress'){for(let i=0;i<(full?210:70);i++){const t=(i+R())/(full?210:70),y=h*(.07+.93*t),r=h*.105*Math.pow(max(0,1-t),.62)*(.55+.45*R())*(t<.08?.7:1),a=R()*6.28;spray(R,out,[cos(a)*r,y,sin(a)*r],[0,y-.5,0],h*(full?.12:.2)*(1-.45*t),1,.5+.4*(r/(h*.105)))}return out}
 const cs=W.filter(q=>q[5]===8||q[5]===24||q[5]===18).map(mean),mid=[0,h*.62,0];const n=full?(kind==='olive'?170:210):52,sz=h*(kind==='olive'?.27:.3)*(full?1:1.7);
 for(let i=0;i<n;i++){const c=cs[floor(R()*cs.length)].map((v,j)=>v+(R()-.5)*h*.1);const rad=hypot(c[0],(c[1]-mid[1])*1.2,c[2])/(h*.42);spray(R,out,c,mid,sz*(.75+R()*.5),kind==='olive'?0:1,clamp(.42+.6*rad,.35,1.05))}return out}
export const parts={
 olive:(s=1,full=true)=>parts.tree('olive',s,5,full),cypress:(s=1,full=true)=>parts.tree('cypress',s,8,full),shade:(s=1,full=true)=>parts.tree('broad',s,7,full),
 tree:(kind,s=1,h=5,full=true)=>{const k=['T',kind,s,h,full].join();if(!cache.has(k))cache.set(k,tree(kind,s,h,full));return cache.get(k)},
 stall:(c,s=1)=>kit('st'+c,()=>K.stall(0,0,1,c),s),

 basket:(s=1)=>kit('ba',()=>K.marketBasket(0,0,0),s),
 house:(w,d,h,s=1,up=false)=>kit(`h${w},${d},${h},${up}`,()=>{K.KIT.upper=up;K.house(0,0,w,d,h);K.KIT.upper=true},s),
};
export const box=(...a)=>K.collect(()=>K.box(...a));

// ---------- Jerusalem of today, neighbourhood by neighbourhood ----------
// `hard` is 1 to 3, by how often a player who jumps late and wanders between the lanes falls there
export const LEVELS=[
 // Agrippas Street, the covered Etz Hayim Street and its alleys, the open Mahane Yehuda Street, then the light rail
 {name:'מחנה יהודה',hard:3,bell:'הרכבת יוצאת אל גשר המיתרים',toy:'קופצים על גג הרכבת הקלה',item:['ארגז תפוזים','ui/i_crate.webp'],pal:0,clear:7,modern:true,at:[-60,-130],size:260,build(b){
  b.roof(0,13,{pots:1,sign:1}).roof(3.4,9,{lamp:1,dy:-.6}).hall(3.6,17,{sign:1,lamp:-1}).hall(3.4,15,{sign:1}).hall(3.4,15,{sign:1,lamp:1}).hall(3.4,15,{sign:1}).awn(1.4).roof(.25,10,{dy:3.4,pic:'cat',lamp:-1,secret:1}).slide(9,3.4).hall(.8,15,{sign:1}).hall(3.4,15,{sign:1,lamp:1})
  .roof(3.8,8,{kit:1}).roof(3.8,8,{lamp:-1,sign:1}).roof(3.8,8,{dome:0,pots:1}).awn(1.4).roof(.25,10,{dy:3.2,pic:'pom'}).open(24,4.2).roof(0,10,{lamp:1,kit:-1,sign:1}).roof(3.8,9,{lamp:-1})
  .climb(9,3.4,{pots:1,quiet:1}).open(26,4.6).roof(0,10,{lamp:1,tree:1}).roof(3.8,9,{sign:1,lamp:-1}).slide(9,2.6)
  .fill(208).slide(8,2).tram(118).awn(1.4).roof(.25,11,{dy:3.5,lamp:1,kit:1,pic:'cat'}).roof(4,9,{}).fill(24).home(4.2,{})}},
 // small stone houses with red tiles, courtyards and washing lines
 {name:'נחלאות',hard:2,toy:'מחליקים על רעפים אדומים',item:['מפתח לבית בנחלאות','ui/i_key.webp'],pal:0,clear:7,modern:true,red:.8,low:true,at:[190,340],size:260,build(b){
  b.roof(0,13,{tree:1,bloom:-1}).roof(3.6,10,{lamp:1,dy:.6,sign:1}).tile(9,3.4).roof(.6,9,{kit:-1,bloom:1}).roof(4,9,{dy:.8,pots:1}).awn(1.4).roof(.25,10,{dy:3.4,lamp:-1}).line(24,4)
  .roof(0,10,{lamp:-1,bloom:1}).climb(9,3.8,{pots:1}).roof(4,8,{dy:.6,tree:-1}).tile(10,3.8).roof(.6,10,{lamp:1,secret:-1,sign:1}).roof(4,9,{kit:1})
  .awn(1.4).roof(.25,10,{dy:3.6,bloom:-1}).line(26,4.6).roof(0,9,{bloom:1,sign:1}).roof(4,9,{lamp:-1,pots:1}).climb(8,3.8,{lamp:-1})
  .tile(10,4,.8).roof(.6,9,{lamp:-1}).roof(4,9,{dy:.9,lamp:1,tree:-1,sign:1}).climb(9,4,{bloom:-1}).line(24,4).roof(0,9,{pic:'pom',tree:1})
  .roof(4,9,{bloom:1,sign:1}).awn(1.4).roof(.25,9,{dy:3.4,lamp:1,kit:-1}).tile(9,3.6,.8).roof(.6,10,{pots:1}).roof(4,9,{bloom:-1,lamp:1}).fill(16).home(4.2,{})}},
 // the ramparts walk from the Tower of David to Zion Gate, and the domed roofs of the Jewish Quarter up to the Hurva
 {name:'טיילת החומות',hard:3,toy:'רצים על חומות העיר העתיקה',item:['בייגלה ירושלמי','ui/i_bagel.webp'],pal:1,clear:8,modern:true,domes:.55,low:true,at:[1470,1240],size:430,build(b){
  b.roof(0,8,{wall:2,lamp:1}).roof(0,17,{wall:1}).roof(3.8,15,{wall:1}).rampart({gap:3.6}).awn(1.4).roof(.25,9,{dy:3.4,wall:2,lamp:-1}).slide(9,3.4).roof(.6,18,{wall:1}).roof(3.8,16,{wall:1}).rampart({gap:4,kit:1})
  .line(26,3.6).roof(0,17,{wall:1}).roof(3.8,9,{wall:2,lamp:1}).roof(0,18,{wall:1}).roof(3.8,16,{wall:1,secret:0}).rampart({gap:3.8}).line(26,3.2).roof(0,17,{wall:1}).climb(8,3.4,{pots:1}).slide(9,3.4).roof(.6,17,{wall:1}).fillWall(330).rampart({gap:4,kit:-1})
  .roof(4,10,{sign:1,lamp:1}).roof(4,9,{dome:1,secret:-1}).line(24,3.6).roof(0,10,{lamp:-1,tree:1}).awn(1.4).awn(1.8,{dy:1.4}).roof(.25,9,{dy:3,dome:-1}).slide(10,3.6).roof(.5,14,{kit:1,sign:1})
  .roof(4.2,9,{dome:1,lamp:1}).climb(9,3.6,{}).line(24,4).roof(0,9,{lamp:-1,sign:1}).roof(4,9,{dome:-1,pots:1}).roof(4,9,{lamp:1}).fill(38).home(4.2,{})}},
 // Gazelle Valley Park: the path from the north, along Rehavia stream, over the bird pond and the big lake to the visitors' centre
 {name:'עמק הצבאים',hard:1,toy:'קופצים בין אבני האגם, ליד הצבאים',item:['צבי ארץ ישראלי','ui/i_gazelle.webp'],pal:0,clear:1.5,modern:true,skin:'terrace',herds:4,ducks:9,at:[-1585,2740],size:330,build(b){
  b.terrace(0,13).terrace(3.6,9,{lamp:1}).terrace(3.8,16).trunk(2.6,8).terrace(3,10,{kit:1}).hide(8,3.2).awn(1.4).terrace(.25,10,{dy:-1.2,lamp:-1}).terrace(3.8,16).until(500,[b=>b.trunk(2.6,8),b=>b.terrace(3,9,{lamp:1}),b=>b.terrace(3.8,16)])
  .hide(8,3.2,{lamp:1}).cable(24,1.5).terrace(0,10,{tree:1,secret:1}).until(418,[b=>b.deck(3.4,10,{lamp:1}),b=>b.terrace(3.6,16),b=>b.trunk(2.8,9)])
  .terrace(3,9,{kit:-1}).steps(20,372).deck(2.6,9,{lamp:-1}).steps(8,344).terrace(3,9,{lamp:1}).cable(26)
  .deck(0,11,{lamp:1}).steps(9,276).deck(2.6,16,{}).steps(8,238).deck(2.6,10,{kit:1}).steps(10,216).terrace(3,10,{lamp:-1})
  .awn(1.4).terrace(.25,15).until(60,[b=>b.trunk(2.6,8),b=>b.terrace(3,16),b=>b.deck(3.4,10,{lamp:1}),b=>b.terrace(3.6,9,{lamp:-1})]).hide(8,3.2).awn(1.4).until(20,[b=>b.terrace(.25,9,{dy:-1})]).home(4,{})}},
 // Jaffa Street: over the shops, on the trains of the red line to Zion Square, over its houses, and on to City Hall
 {name:'רחוב יפו',lion:'wing',hard:2,toy:'קופצים מרכבת לרכבת',bell:'הקו האדום יוצא לדרך',item:['הרכבת הקלה','ui/i_tram.webp'],people:44,pal:0,clear:7,modern:true,street:true,at:[600,262],size:300,build(b){
  b.roof(0,13,{sign:1,pots:1}).roof(3.6,9,{lamp:1}).roof(3.8,15,{}).awn(1.4).roof(.25,10,{dy:3,lamp:-1,secret:1}).roof(3.8,9,{sign:1,kit:1}).until(712,[b=>b.roof(3.8,9,{lamp:1})]).ride(5)
  .awn(1.4).roof(.25,10,{dy:3.5,lamp:1,sign:1}).roof(3.8,15,{}).roof(3.8,9,{kit:1,pic:'cat'}).line(24,3.6).roof(0,9,{lamp:-1}).roof(3.8,9,{tree:1}).until(222,[b=>b.roof(3.8,9,{lamp:1}),b=>b.roof(3.8,15,{})]).ride(2)
  .awn(1.4).roof(.25,10,{dy:3.5,lamp:1,kit:-1}).until(20,[b=>b.roof(3.8,9,{lamp:-1})]).home(4.2,{})}},
 // through Bloomfield Garden, over the red roofs of the first quarter outside the walls, past the windmill, along Mishkenot Sha'ananim, down to the Cinematheque
 {name:'ימין משה',lion:'sit',hard:2,toy:'על הגגות האדומים, לרגלי טחנת הרוח',item:['טחנת הרוח','ui/i_mill.webp'],people:30,pal:0,clear:6,modern:true,red:.9,low:true,things:'garden',at:[1121,1441],size:230,build(b){
  const G={clr:1.5};
  b.terrace(0,13,{...G,tree:1}).terrace(3.6,9,{...G,lamp:1}).terrace(3.8,16,G).awn(1.4).terrace(.25,10,{...G,dy:.5,kit:1})
  .climb(9,3.8,{pots:1}).awn(1.4).roof(.25,10,{dy:3,bloom:1,lamp:-1}).roof(4,15,{sign:1}).tile(9,3.4).roof(.6,10,{bloom:-1,lamp:1}).roof(4,9,{tree:1,secret:-1})
  .until(330,[b=>b.roof(3.8,15,{bloom:1}),b=>b.awn(1.4).roof(.25,10,{dy:3.2,sign:1,lamp:1}),b=>b.tile(9,3.4).roof(.6,15,{}),b=>b.roof(4,9,{bloom:-1,pots:1})])
  .line(24,3.6).roof(0,10,{lamp:-1,kit:-1,bloom:1}).climb(9,3.4,{pots:1}).roof(4,15,{sign:1})
  .until(206,[b=>b.tile(9,3.4).roof(.6,15,{}),b=>b.roof(4,9,{bloom:1,lamp:1})])
  // the long roof of Mishkenot Sha'ananim
  .roof(3.8,11,{skin:'mishkenot',quiet:1}).until(133,[b=>b.roof(0,16,{skin:'mishkenot'})])
  .cable(26,1.5).terrace(0,13,{...G,lamp:1}).terrace(3.8,16,G).until(62,[b=>b.terrace(3.6,9,G),b=>b.terrace(3.8,16,G)])
  .terrace(3.6,10,{...G,kit:1,lamp:-1}).terrace(3.6,9,{...G,secret:1}).awn(1.4).terrace(.25,15,G).home(3.8,G)}},
 // Ein Karem: from the viewpoint above the golden domes, down the terraces of the convents, over Mary's Spring, and by the roofs of the village to the tower of St John
 {name:'עין כרם',hard:2,toy:'מכיפות הזהב אל מעיין מרים',item:['כד מים מהמעיין','ui/i_jug.webp'],people:28,pal:0,clear:6,modern:true,red:.5,low:true,things:'garden',at:[-4960,2200],size:330,build(b){
  const G={clr:1.5};
  b.terrace(0,14,{...G,tree:1}).terrace(3.2,10,{...G,lamp:1}).terrace(3.4,16,G).terrace(3.2,10,{...G,kit:1})
  .until(600,[b=>b.terrace(3.4,16,G),b=>b.terrace(3.2,11,{...G,lamp:-1}),b=>b.awn(1.4).terrace(.25,12,{...G,dy:-.6})])
  .hide(8,3.2).cable(26,1.5).terrace(0,12,{...G,secret:1,lamp:1})
  .until(400,[b=>b.terrace(3.4,16,G),b=>b.terrace(3.2,12,{...G,tree:-1}),b=>b.terrace(3.4,10,{...G,lamp:-1})])
  .climb(9,3.6,{pots:1}).roof(3.6,15,{bloom:1}).awn(1.4).roof(.25,10,{dy:3,lamp:1}).tile(9,3.4).roof(.6,15,{kit:-1})
  .until(262,[b=>b.roof(3.8,15,{bloom:-1}),b=>b.roof(3.6,10,{tree:1,lamp:-1})]).line(24,3.6).roof(0,10,{lamp:1,pots:1})
  .until(120,[b=>b.roof(3.8,15,{bloom:1}),b=>b.awn(1.4).roof(.25,10,{dy:3,lamp:-1}),b=>b.tile(9,3.4).roof(.6,15,{}),b=>b.roof(3.6,10,{pots:1})])
  .roof(3.6,10,{kit:1,secret:-1,lamp:1}).until(30,[b=>b.roof(3.8,15,{}),b=>b.roof(3.6,10,{lamp:-1,tree:1})]).home(3.8,{open:true})}},
 {name:'העיר העתיקה',hard:3,toy:'על הגגות, מהרובע היהודי עד ויה דולורוזה',item:['פינג׳אן של קפה','ui/i_coffee.webp'],people:30,pal:1,clear:7,modern:true,domes:.6,low:true,at:[1812,810],size:240,build(b){
  // the Jewish Quarter, above Habad Street
  b.roof(0,10,{lamp:1,tree:1}).roof(3.8,16,{}).roof(4,9,{dome:-1,pots:1}).awn(1.4).roof(.25,10,{dy:3.2,sign:1,lamp:-1}).line(24,3.6).roof(0,16,{}).roof(4,9,{dome:1,kit:-1}).roof(3.8,10,{bloom:1,sign:1,lamp:1})
  .climb(9,3.4,{pots:1}).slide(10,3.4).roof(.6,15,{}).roof(4,9,{dome:-1,secret:1})
  .fill(470,[b=>b.roof(3.8,16,{}),b=>b.roof(4,9,{dome:1,lamp:-1}),b=>b.awn(1.4).roof(.25,10,{dy:3,sign:1}),b=>b.line(22,3.6).roof(0,15,{})],30)
  // over the covered markets, from David Street along Beit HaBad Street
  .line(26,3.4).roof(0,17,{skin:'souk'}).roof(3.8,17,{skin:'souk'}).roof(3.8,9,{skin:'souk',lamp:1,dome:-1}).awn(1.4).awn(1.8,{dy:1.4}).roof(.25,17,{skin:'souk',dy:2.6}).roof(4,10,{skin:'souk',kit:1}).slide(10,3.4).roof(.5,17,{skin:'souk'})
  .fill(215,[b=>b.roof(3.8,17,{skin:'souk'}),b=>b.roof(3.8,10,{skin:'souk',lamp:1}),b=>b.line(23,3.4).roof(0,17,{skin:'souk'}),b=>b.roof(4,9,{dome:1,sign:1}),b=>b.awn(1.4).roof(.25,17,{skin:'souk',dy:2.8})],30)
  // along Via Dolorosa, up to the viewing roof of the Austrian Hospice
  .roof(4,10,{sign:1,bloom:-1,lamp:-1}).roof(3.8,16,{}).line(24,3.6).roof(0,9,{kit:1,tree:-1}).roof(4,9,{dome:1,secret:-1}).climb(9,3.4,{pots:1}).slide(9,3.4).roof(.6,15,{})
  .fill(50,[b=>b.roof(3.8,9,{lamp:1,sign:1}),b=>b.roof(4,16,{}),b=>b.awn(1.4).roof(.25,10,{dy:3,dome:-1})],30).climb(9,3.2,{}).home(4,{})}},
 // Mount Scopus: the botanical garden, the bridge, the campus roofs beside the library's dome and above the amphitheatre, and the look over the Old City
 {name:'הר הצופים',hard:3,toy:'מהגן הבוטני לתצפית על העיר העתיקה',item:['ספר מהספרייה','ui/i_book.webp'],people:32,pal:0,clear:6,modern:true,things:'campus',at:[3030,-860],size:300,build(b){
  const G={clr:1.5};
  b.terrace(0,13,{...G,tree:1}).terrace(2.7,9,{...G,lamp:1}).terrace(2.9,16,G).deck(2.5,12,{}).terrace(2.6,10,{...G,kit:1}).awn(1.4).terrace(.25,15,{...G,dy:.4})
  .until(485,[b=>b.terrace(2.7,9,{...G,lamp:-1}),b=>b.deck(2.5,11,{}),b=>b.terrace(2.9,16,G)]).cable(26,1.5).terrace(0,10,{...G,secret:1})
  .climb(9,3.6,{pots:1}).awn(1.4).roof(.25,10,{dy:2.4,lamp:-1}).roof(3,16,{}).line(24,3.6).roof(0,10,{kit:-1,bloom:1})
  .until(265,[b=>b.roof(2.9,15,{}),b=>b.awn(1.4).roof(.25,10,{dy:2.8,lamp:1}),b=>b.roof(3,9,{tree:-1,pots:1})])
  .climb(9,3.4,{}).slide(10,3.6).roof(.6,16,{}).roof(3,9,{lamp:-1,bloom:-1})
  .until(110,[b=>b.roof(2.9,16,{}),b=>b.line(23,3.4).roof(0,10,{lamp:1}),b=>b.roof(3,9,{pots:1,tree:1})])
  .roof(2.9,10,{kit:1,lamp:1}).awn(1.4).awn(1.8,{dy:1.2}).roof(.25,16,{dy:2}).until(46,[b=>b.roof(2.9,9,{lamp:-1,secret:-1}),b=>b.roof(2.9,16,{})]).home(4,{})}},
 // Sacher Park: the whole valley from Bezalel Street south, over lawns, picnic tables and the playground, under the hill of the Knesset
 {name:'גן סאקר',lion:'sit',hard:1,toy:'מגלשות, מדשאות וכלבים שמחים',item:['מנגל בגן סאקר','ui/i_grill.webp'],people:26,dogs:9,crows:3,parakeets:9,pal:0,clear:1.5,modern:true,skin:'lawn',at:[-470,560],size:300,build(b){
  b.lawn(0,13,{tree:1}).lawn(3.6,9,{lamp:1}).lawn(3.8,16).table(2.6,7).lawn(3,10,{kit:1}).frame(8,3.4).chute(10,3.4).lawn(.6,16)
  .until(610,[b=>b.lawn(3.6,9,{lamp:1}),b=>b.lawn(3.8,16),b=>b.table(2.6,7)]).awn(1.4).lawn(.25,15,{dy:-.6})
  .frame(8,3.2,{lamp:1}).cable(26,1.5).lawn(0,10,{tree:-1,secret:1}).lawn(3.6,16).frame(8,3.2).frame(8,3,{}).chute(14,5.6).lawn(.6,15)
  .until(400,[b=>b.table(2.6,7).table(2.4,6),b=>b.lawn(3,9,{lamp:-1}),b=>b.lawn(3.8,16)]).lawn(3.6,10,{kit:-1}).awn(1.4).awn(1.8,{dy:1.2}).lawn(.25,15)
  .until(250,[b=>b.frame(8,3.4).chute(10,3.4).lawn(.6,15),b=>b.lawn(3.8,9,{lamp:1}),b=>b.deck(3,11,{}),b=>b.lawn(3.2,16)])
  .frame(8,3.4,{lamp:-1}).cable(26,1.5).lawn(0,15).lawn(3.6,10,{kit:1}).lawn(3.8,9,{secret:-1})
  .until(50,[b=>b.table(2.6,7),b=>b.lawn(3,16),b=>b.awn(1.4).lawn(.25,10,{lamp:1,dy:-.6}),b=>b.lawn(3.8,15)]).frame(8,3.4).chute(10,3.4).lawn(.6,9).home(3.8,{})}},
 // the Biblical Zoo: from the lake with the two islands, along the savannah and Elephants' Road, to Noah's Ark
 {name:'גן החיות התנ״כי',hard:1,toy:'ליד הפילים והג׳ירפות, עד תיבת נח',item:['תיבת נח','ui/i_ark.webp'],people:30,ducks:7,parakeets:7,beasts:true,pal:0,clear:1.5,modern:true,skin:'lawn',at:[-3790,4390],size:330,build(b){
  b.lawn(0,13,{tree:1}).lawn(2.8,9,{lamp:1}).deck(2.8,14,{}).lawn(3,16).table(2.4,7).lawn(2.8,10,{kit:1}).awn(1.4).lawn(.25,15,{dy:-.6})
  .until(760,[b=>b.deck(3,12,{lamp:1}),b=>b.lawn(3.4,16),b=>b.trunk(2.6,8)]).hide(8,3.2).cable(26,1.5).lawn(0,10,{tree:-1,secret:1})
  .until(560,[b=>b.lawn(3.4,9,{lamp:-1}),b=>b.lawn(3.6,16),b=>b.trunk(2.6,8),b=>b.deck(3,14,{})]).frame(8,3.4,{lamp:1}).chute(10,3.4).lawn(.6,16)
  .lawn(3.2,10,{kit:-1}).awn(1.4).awn(1.8,{dy:1.2}).lawn(.25,15,{lamp:1})
  .until(300,[b=>b.table(2.6,7),b=>b.lawn(3.2,16),b=>b.deck(3,11,{lamp:-1}),b=>b.lawn(3.4,9)]).hide(8,3.2,{lamp:1}).cable(26,1.5).lawn(0,15)
  .until(120,[b=>b.lawn(3.2,9,{lamp:1}),b=>b.deck(3,14,{}),b=>b.lawn(3.4,16)]).lawn(3,10,{kit:1}).lawn(3.4,9,{secret:-1})
  .until(34,[b=>b.trunk(2.6,8),b=>b.lawn(3,15,{lamp:-1})]).home(3.4,{open:true})}},
];
// the market once more, on an evening after rain
LEVELS.push({...LEVELS[0],name:'ערב במחנה יהודה',toy:'השוק אחרי הגשם, בין הפנסים',item:['פנס מהשוק','ui/i_lamp.webp'],of:0,night:true,at:[-360,30],size:60});

// sky top, sky middle, horizon, sun colour, light on the ground side, strength of the sun
export const PALS=[
 [0x8fb6d6,0xf6dcc0,0xffc791,0xffe0b0,0xb98a6a,3.7],[0x9cb4d8,0xf8d3c0,0xffb98c,0xffd9a8,0xb9806c,3.7],[0x86b8cf,0xf7e2c4,0xffcf9a,0xffe6bc,0x86a09a,3.7],
 [0xa2aed6,0xf9cdbd,0xffae86,0xffd2a0,0xb07a70,3.7],[0x98b8cc,0xf6d8b4,0xffc07a,0xffdca4,0x9a9468,3.7],[0x8cacd4,0xfad0b0,0xffb176,0xffd49c,0xba8262,3.7],[0x7fb2dc,0xfbdccb,0xffc9ae,0xffe4c4,0xa89078,3.7],[0x5f97cf,0xf3d3bd,0xffb27c,0xffd6a0,0xb0a294,3.7]];

const CREAM=[0xf6e6c8,0xf0dcb8,0xfaecd2,0xecd2a8,0xf4dcc4],DYE=[0xb33a3a,0xd98a4a,0x7f8f56,0xc65f52,0xe2b35c];

class Builder{
 constructor(L,seed){this.L=L;this.r=rng(seed);this.x=0;this.y=0;this.z=0;this.yaw=0;this.plats=[];this.items=[];this.route=[];this.chunks=[];this.fx=[];this.lines=[];this.last=null;this.n=0;this.gi=0;this.obstacles=new Obstacles(this);this.scatter=new Scatter;
  const D=this.D=CITY.lv[L.lv],G=D.guide;this.g=[];for(let i=0;i<G.length-1;i++){const[a,b]=[G[i],G[i+1]],l=hypot(b[0]-a[0],b[1]-a[1]);for(let k=0;k<l;k++)this.g.push([lerp(a[0],b[0],k/l),lerp(a[1],b[1],k/l)])}
  [this.x,this.z]=this.g[0];this.yaw=Math.atan2(this.x-this.g[14][0],this.z-this.g[14][1]);this.ground=new Ground(this.x,this.z,L.clear,D.water,D.isles,D.level,D.steep);this.waters=this.ground.waters;this.tufts=[]}
 get gy(){return this.y-(this.clr||this.L.clear)-2.5}
 // turn towards the next stretch of the real street, a little at a time
 aim(d,m=.42){let b=1e9,j=this.gi;for(let i=this.gi;i<min(this.g.length,this.gi+60);i++){const e=hypot(this.g[i][0]-this.x,this.g[i][1]-this.z);if(e<b){b=e;j=i}}this.gi=j;const q=this.g[min(this.g.length-1,j+Math.round(d)+3)];let a=(Math.atan2(this.x-q[0],this.z-q[1])-this.yaw+PI*5)%(2*PI)-PI;this.yaw+=clamp(a,-m,m)}
 pin(l,c=this.L.clear){for(let i=0;i<=l;i+=4)this.ground.pin(this.x-sin(this.yaw)*i,this.z-cos(this.yaw)*i,this.y-c)}
 // more roofs, until so many metres of the real street are left
 fill(n,deck,most=14){const k=deck||[b=>b.roof(3.8,9,{sign:1,pots:1}),b=>b.roof(4,9,{lamp:1}),b=>b.awn(1.4).roof(.25,10,{dy:3.2,tree:1}),b=>b.line(22,3.8).roof(0,9,{lamp:-1,sign:1}),b=>b.roof(3.8,9,{bloom:this.L.red?1:0,sign:1})];for(let i=0;i<most&&this.left()>n+9;i++)k[i%k.length](this);return this}
 fillWall(n){for(let i=0;i<14&&this.left()>n+12;i++)i%3===2?this.roof(0,8,{wall:2,lamp:i%2?1:-1}).roof(0,16,{wall:1}):this.roof(3.8,16,{wall:1});return this}
 left(){this.aim(0,0);return this.g.length-this.gi}
 fwd(d){this.x-=sin(this.yaw)*d;this.z-=cos(this.yaw)*d}
 at(lx,lz,c=this){return[c.x+lx*cos(c.yaw)+lz*sin(c.yaw),c.z-lx*sin(c.yaw)+lz*cos(c.yaw)]}
 load(){return new Bins}
 bin(){const i=floor(this.n/4);return this.chunks[i]||(this.chunks[i]=new Bins(this.scatter))}
 turn(d=0){this.yaw+=d*PI/180}
 mark(y=this.y){this.route.push([this.x,y,this.z])}
 pom(x,y,z){this.items.push({t:'pom',x,y,z,r:1.25})}
 arc(g,dy,h=1.8,n=3,dx=0){for(let i=1;i<=n;i++){const t=i/(n+1),[x,z]=this.at(dx*t,-g*t);this.pom(x,this.y+dy*t+h*4*t*(1-t)*.8+1,z)}}
 plat(o){const p={yaw:this.yaw,c:cos(this.yaw),s:sin(this.yaw),slope:0,...o};this.plats.push(p);return p}

 roof(gap,len,o={}){
  const w=o.w||(o.wall===1?4.4:7.6);this.aim(gap+len,o.straight?0:o.wall===2?.7:gap<1?.24:.72);this.clr=o.clr||(o.hall?6.2:o.wall?11:this.L.clear);let dy=o.dy||0;
  if(gap>2&&!o.quiet){const a=this.at(0,-gap-len/2),e=this.ground.base(a[0],a[1])+this.clr-this.y;dy=clamp(e*.7+dy*.35,this.L.skin?-1.5:-.95,.95)}
  // the roofs do not stand in one line: each next one is a little to the side
  let dx=0;if(gap>2&&this.last&&!o.quiet&&!o.wall&&!o.hall&&!o.guard){this.zig=-(this.zig||1);dx=this.zig*(1.7+this.r()*1.3)}
  if(gap>2&&this.last&&!o.quiet)this.arc(gap,dy,1.8,3,dx);
  this.fwd(gap);[this.x,this.z]=this.at(dx,0);this.y+=dy;this.mark();const y=this.y;this.pin(len,this.clr);if(o.sign)o.sign=streetAt(this.D,...this.at(0,-len/2),this.was)||0;if(o.sign)this.was=o.sign.split('|')[0];this.fwd(len/2);this.n++;
  const p=this.plat({kind:'roof',hall:o.hall||0,x:this.x,z:this.z,y,hx:w/2,hz:len/2,b:-99,guard:o.guard||o.wall||0});this.last=p;
  // something to go around, to squeeze through, or to jump over
  const plain=!o.plain&&!o.home&&!o.rise&&!o.kit&&!o.dome&&!o.tree&&!o.quiet&&o.wall!==2;const spots=!plain?[]:len>=15?[len*.18,-len*.2]:len>=8.5&&gap>.2?[o.lamp?len*.1:-len*.1]:[];o.busy=0;
  for(const lz of spots){const q=this.obstacles.place(p,o.hall?'hall':o.wall?'wall':o.skin||this.L.skin||this.L.things||'roof',w-.4,lz+(this.r()-.5),spots.length<2?o.lamp||0:0);o.busy=q.side;o.dodge=1;for(const e of[1.2,-1.2]){const[a,c]=this.at(q.x,lz+e);this.route.push(Object.assign([a,y,c],{around:1}))}for(const[fx,fy,fz]of q.fruit){const[u,v]=this.at(fx,fz);this.pom(u,y+fy,v)}}
  this.building(p,w,len,y,o);
  const c={x:this.x,z:this.z,yaw:this.yaw},pt=(lx,lz)=>this.at(lx,lz,c),R=this.r,B=this.bin();
  const put=(f,lx,lz,yy=0,rot=0,s=1)=>{const[x,z]=pt(lx,lz);B.add(f,x,y+yy,z,this.yaw+rot,s)};
  if(o.lamp){const s=o.lamp,[x,z]=pt(s*(w/2-1.1),-len*.18);this.lamp(x,y,z)}
  if(o.kit){const[x,z]=pt(o.kit*(w/2-1.2),len*.22);const[bx,bz]=[o.kit*(w/2-1.2),len*.22];put(box(0,0,0,1.5,.75,1.5,0xe9d3a8,5),bx,bz);this.plat({kind:'crate',x,z,y:y+.75,hx:.75,hz:.75,b:y});this.items.push({t:'kit',x,y:y+.75,z,r:2.1,yaw:this.yaw+PI-o.kit*.5})}
  if(o.stall){const s=o.stall,[x,z]=pt(s*(w/2-.9),-len*.05);put(parts.stall([0x9d3a34,0xb9763a,0x6f7c4a][floor(R()*3)],1+floor(R()*3)),s*(w/2-.2),-len*.1,0,s>0?-PI/2:PI/2,.8)}
  if(o.pots){for(let i=0;i<3;i++){this.jar(...pt(-w/2+.75+i*.1,-len/2+1.4+i*1.1),y,i)}this.basket(...pt(w/2-.9,-len/2+1.5),y,R()*6)}
  if(!o.tomb&&!o.wall&&!o.hall&&!this.L.skin&&w>5){const s=R()<.5?1:-1;if(R()<.75)this.planter(...pt(s*(w/2-.55),-len/2+.6),y);if(R()<.5)this.planter(...pt(-s*(w/2-.55),len/2-.6),y);if(R()<.35)this.basket(...pt(-s*(w/2-.7),-len/2+.8),y,R()*6)}
  if(o.tree){const s=o.tree;put(K.collect(()=>{K.box(0,0,0,1.7,.55,1.7,0xe6d2aa,4);K.box(0,.5,0,1.4,.08,1.4,0x8a6a48,0)}),s*(w/2-1),-len*.3);put(parts.olive(1+floor(R()*4)),s*(w/2-1),-len*.3,.5,R()*6,.66)}
  if(o.dome){const s=o.dome,r=1.25,lx=s*(w/2-1.1),lz=len*.05,[x,z]=pt(lx,lz);const m=new T.Matrix4().makeTranslation(x,y+.25,z);B.geo(new T.SphereGeometry(r,20,10,0,2*PI,0,PI/2),m,0xfdf1dc,'plaster');B.geo(new T.CylinderGeometry(r+.12,r+.12,.3,20),new T.Matrix4().makeTranslation(x,y+.14,z),0xeed9b4,'plaster');B.geo(new T.SphereGeometry(.16,8,6),new T.Matrix4().makeTranslation(x,y+r+.3,z),this.L.modern?0xf1e8d6:0xe2a93c,this.L.modern?'plaster':'gold');this.plat({kind:'dome',x,z,y:y+.25,r:r+.1,hx:r,hz:r,b:y})}
  if(o.carpet){const L2=min(len-3,9);B.add(K.collect(()=>{for(let i=0;i<18;i++){const a=L2*(i/18-.5),e=L2/18;K.box(0,.02,a+e/2,2.3,.04,e,i%6===0?0xf3d9a4:i%6===3?0xd98a4a:0xb0353a,6)}for(const s of[-1,1])K.box(s*1.22,.02,0,.16,.045,L2,0xf0cf8c,6)}),c.x,y,c.z,this.yaw);this.fx.push({t:'carpet',x:c.x,z:c.z,y,hx:1.6,hz:L2/2,yaw:this.yaw})}
  if(o.palm){const s=o.palm;put(parts.tree('broad',2,7,true),s*(w/2+2.2),0,this.gy-y,1,1.05)}
  if(o.tomb){put(K.collect(()=>{K.box(0,0,0,2.6,2.6,2.6,0xeed9b2,3);K.box(0,2.6,0,3,.3,3,0xfff0d4,4);K.pillar(0,2.9,0,1.2,.7,1.15,0xeed9b2,4,14);K.pillar(0,3.6,0,1.05,2.3,.12,0xf5e4c4,4,14)}),w/2-1.6,-len*.1)}
  if(o.secret){const s=o.secret,g=4.6;const[x,z]=pt(s*(w/2+g+1.8),-1);const q=this.plat({kind:'roof',x,z,y:y+.8,hx:1.8,hz:1.8,b:-99,side:1});this.building(q,3.6,3.6,y+.8,{});this.items.push({t:'secret',x,y:y+1.8,z,r:1.3});this.pom(...(([a,b])=>[a,y+2.6,b])(pt(s*(w/2+g*.4),-1)))}
  if(o.dodge);else if(o.wall===1)for(let i=0;i<len/2.4-1;i++){const[x,z]=pt(sin(i*.9)*1.1,len/2-1.8-i*2.4);this.pom(x,y+.8,z)}
  else if(len>=11)for(let i=-1;i<=1;i++){const[x,z]=pt(0,i*2.2-1);this.pom(x,y+.8,z)}
  this.fwd(len/2);this.mark();return this}
 // The city wall of the first game: a tower, the walk behind the battlements, a breach to jump, and a second tower.
 rampart(o={}){const t=o.turn||0;return this.roof(o.gap??3.8,8,{dy:o.dy??.8,wall:2,lamp:1,tree:0}).roof(0,17,{wall:1}).roof(3.8,13,{wall:1,dy:-.7,turn:t}).roof(0,8,{wall:2,lamp:-1,kit:o.kit,pots:o.pots})}
 bulwark(p,w,len,y,wide){const R=this.r,B=this.bin(),W=w+1.1,G=this.gy-y-2;
  B.add(K.collect(()=>{K.box(0,G,0,W,-G-.34,len-.02,0xdcc296,3);K.box(0,-.34,0,W+.24,.34,len,0xf0e2c6,107);K.box(0,-1.5,0,W+.3,.2,len-.02,0xecd7ae,4);
   const M=(x,z,a,b)=>{K.box(x,0,z,a,.86,b,0xe6d0a4,3);K.box(x,.86,z,a+.12,.12,b+.12,0xf6e8c8,4)};
   for(const s of[-1,1]){K.box(s*(w/2+.27),0,0,.4,.3,len-.02,0xe6d0a4,3);const n=Math.round(len/1.7);for(let i=0;i<n;i++)M(s*(w/2+.27),(i+.5-n/2)*len/n,.44,.86);
    for(let i=0;i<len/4.2-.5;i++)K.box(s*(W/2+.005),-3.4,(i+.5)*4.2-len/2,.03,1.15,.2,0x4a3a2c,0);
    if(wide)for(const e of[-1,1]){M(s*2.85,e*(len/2-.25),.86,.44);K.box(s*3.1,0,e*(len/2-.25),1.5,.3,.4,0xe6d0a4,3)}}
   if(wide)K.box(0,G,0,W+1.2,-G-9,len+1.2,0xd2b688,3)}),p.x,y,p.z,p.yaw);
  const f=[];for(let i=0;i<46;i++){const s=i%2?1:-1,t=R(),c=[s*(W/2+.12),.1-t*t*3.6,(s*.22+(R()-.5)*.3)*len];spray(R,f,c,[c[0]-s*1.5,c[1]-.4,c[2]],.5+R()*.4,1,.7+R()*.35)}B.add(f,p.x,y,p.z,p.yaw);
  if(wide)for(const s of[-1,1])for(const e of[-1,1]){const[x,z]=this.at(s*2.95,e*(len/2-.25),p);this.fx.push({t:'solid',x,y,z,r:.42})}}
 // today's Jerusalem
 // a steep way down; `draw` makes what it looks like
 ramp(len,drop,gap,draw){this.aim(gap+len,.24);this.fwd(gap);this.mark();const y=this.y;this.clr=this.clr||this.L.clear;this.fwd(len/2);this.n++;const p=this.plat({kind:'slide',x:this.x,z:this.z,y:y-drop/2,hx:2.5,hz:len/2,b:-1e3,thin:1,slope:drop/len});draw(p);
  for(let i=0;i<4;i++){const t=(i+.8)/4.6,[x,z]=this.at(sin(i*1.4)*1.2,len/2-len*t);this.pom(x,y-drop*t+.9,z)}this.y-=drop;this.fwd(len/2);this.mark();return this}
 tile(len,drop,gap=.25){this.clr=this.L.clear;return this.ramp(len,drop,gap,p=>Shuk.tiles(this,p,len,drop))}
 hall(gap,len,o={}){return this.roof(gap,len,{...o,w:6.6,hall:1})}
 open(len,drop){this.aim(len,.65);this.y-=drop;this.pin(len,6.4);this.y+=drop;Shuk.street(this,len,drop);return this.line(len,drop)}
 pic(p,kind,w,h,y,lx=0,off=.16){const[x,z]=this.at(lx,p.hz+off,p);this.fx.push({t:'pic',kind,x,y,z,yaw:p.yaw,w,h})}
 jar(x,z,y,i=0){this.fx.push({t:'jar',x,y,z,i,r:.42})}
 // `k` makes them smaller, where the cat is as small as life
 basket(x,z,y,a=0,k=1){const B=this.bin(),R=this.r;B.scan('basket',x,y,z,a,2.6*k);const f=R()<.6?'pom':'apple';for(let i=0;i<9;i++){const q=i<6?i*1.05:i*2.1+1,r=(i<6?.24:.1)*k;B.scan(f,x+cos(a+q)*r*1.15,y+(.12+(i<6?0:.13))*k,z+sin(a+q)*r*.9,R()*6,1.75*k,0xffffff,R()*2)}this.fx.push({t:'solid',x,y,z,r:.5*k})}
 planter(x,z,y,k=1){const B=this.bin(),R=this.r,f=[];B.scan('pot',x,y,z,R()*6,2.7*k);for(let i=0;i<16;i++){const a=R()*6.28,r=R()*.34;spray(R,f,[cos(a)*r,.72+R()*.5,sin(a)*r],[0,.55,0],.55+R()*.2,R()<.75?1:0,.75+R()*.3)}B.add(f,x,y,z,0,k)}
 // the way up to a higher roof: broad steps, as wide as the roof they start on, so that the way runs on without a wall or a hole
 climb(len,h,o={}){return this.stairs(h,o.skin).roof(0,max(6.5,len-2),{...o,rise:h,quiet:1,straight:1})}
 stairs(h,skin){const w=this.last.hx*2,run=h*1.7,len=run+.6,n=Math.round(h/.2),y=this.y,wood=skin==='hide'||skin==='frame',tint=CREAM[floor(this.r()*5)];
  this.aim(len,.24);this.fwd(-.8);this.mark();this.fwd(len/2);this.n++; // they begin on the roof itself: at a bend no corner stays open
  const p=this.plat({kind:'steps',x:this.x,z:this.z,y:y+h/2*len/run,hx:w/2,hz:len/2,b:-99,guard:1,slope:-h/run,peak:y+h}),low=this.gy-y-h/2; // the last bit is level, so that no edge is left at the top
  this.bin().add(K.collect(()=>{for(let i=0;i<n;i++){const top=(i+.7)/n*h-h/2,z=len/2-(i+.5)*run/n;
    if(wood){K.box(0,top-.24,z,w,.24,run/n+.04,i%2?0x9a6b42:0xa97a4e,5);continue}
    K.box(0,low,z,w,top-low-.07,run/n,tint,3);K.box(0,top-.07,z+.02,w,.07,run/n+.05,0xf0e2c6,4)}
   K.box(0,low,.3-len/2,w,h/2-low,.62,wood?0xa97a4e:tint,wood?5:3);
   for(const s of[-1,1]){const x=s*(w/2+.12),up=wood?.75:.42;K.beam([x,-h/2+up,len/2],[x,h/2+up,.6-len/2],wood?.05:.16,wood?0x6e4a2e:0xf0e2c6,wood?5:4,wood?8:4);
    for(let i=0;i<=3;i++){const t=i/3,top=t*h-h/2;wood?K.box(x,low,len/2-t*run,.13,top+up-low,.13,0x6e4a2e,5):0}
    if(!wood)for(let i=0;i<n;i++){const z=len/2-(i+.5)*run/n,top=(i+.7)/n*h-h/2;K.box(x,low,z,.26,top+.36-low,run/n+.01,tint,3)}
    else K.beam([x-s*.1,-h/2-.12,len/2],[x-s*.1,h/2-.12,.6-len/2],.09,0x6e4a2e,5,6)}}),p.x,y+h/2,p.z,p.yaw);
  for(let i=0;i<3;i++){const t=(i+.8)/3.4,[x,z]=this.at(0,len/2-len*t);this.pom(x,y+h*t+.8,z)}
  this.fwd(len/2);this.y=y+h;this.mark();return this}
 home(gap,o={}){this.roof(gap,o.len||12,{w:11,...o,home:1});const p=this.last;this.goal=p;const[x,z]=this.at(0,2.2,{x:p.x,z:p.z,yaw:p.yaw});this.fx.push({t:'home',x,z,y:p.y});
  const B=this.bin(),put=(f,lx,lz,r=0,s=1)=>{const[a,b]=this.at(lx,lz,p);B.add(f,a,p.y,b,p.yaw+r,s)};
  if(!o.open){this.house={p:[[-3.2,-2],[3.2,-2],[3.2,2],[-3.2,2]].map(([a,b])=>this.at(a,b-p.hz+2.3,p)),y:p.y};put(box(0,0,2.02,1.05,2.15,.1,0x2f6f78,0),0,-p.hz+2.3);put(box(0,0,2.03,1.35,2.3,.05,0xf4ead6,4),0,-p.hz+2.3);put(box(.36,1,2.09,.05,.16,.05,0xd9b45a,9),0,-p.hz+2.3)}p.stop=.9;
  this.jar(...this.at(-p.hx+.8,1,p),p.y,3);this.jar(...this.at(-p.hx+.95,2.2,p),p.y,1);this.basket(...this.at(p.hx-.95,1.2,p),p.y,1);this.planter(...this.at(-p.hx+.7,-2,p),p.y);
  put(box(0,0,0,1.7,.55,1.7,0xe6d2aa,4),p.hx-1.3,-1.6);const[a,b]=this.at(p.hx-1.3,-1.6,p);B.add(parts.tree('olive',3,5,true),a,p.y+.5,b,1,.7);return this}
 building(p,w,len,y,o){
  const skin=o.skin||this.L.skin;if(skin){SKINS[skin](this,p,w,len,y,o);return}
  if(this.L.modern&&!o.wall){if(o.hall)Shuk.hall(this,p,w,len,y,o);else Shuk.building(this,p,w,len,y,{...o,bare:p.side||o.home});if(o.sign)this.pic(p,'sign:'+o.sign,2,.78,y-(o.hall?.95:1.35),o.hall?-2.3:-2);if(o.pic)this.pic(p,o.pic,6.4,4,y-2.9);if(o.bloom)Shuk.bloom(this,p,y,o.bloom,len*.18);return}
  if(o.wall){this.bulwark(p,w,len,y,o.wall===2);return}
  const R=this.r,B=this.bin(),h=o.terrace?5:7,base=y-h-.34,tint=CREAM[floor(R()*5)];
  if(o.terrace){B.add(K.collect(()=>{K.box(0,h-2.2+.34,0,w,2.2,len,0xe9d2a4,2);K.box(0,h+.02,0,w+.3,.33,len+.3,0xf6e6c6,4);for(let i=1;i<9;i++)K.box(0,h-2.2-i*2.6+.34,0,w+i*1.5,2.65,len+i*1.5,i%2?0xdcc48e:0xe6d09c,2)}),p.x,base,p.z,p.yaw)}
  else{const f=parts.house(w,len,h,1+floor(R()*4)).map(q=>q[4]===0xd2ac81||q[4]===0xe9cca4||q[4]===0xf1ddb8||q[4]===0xedd5b0||q[4]===0xe2c69b?[...q.slice(0,4),tint,...q.slice(5)]:q);B.add(f,p.x,base,p.z,p.yaw);
   B.add(box(0,this.gy-base-2,0,w-.02,base-this.gy-1.9,len-.02,tint,2),p.x,base,p.z,p.yaw);
   if(w>5){const J=kit(`jn${w},${len}`,()=>{const F=K.joineryPlane(0,0,len/2,1);for(const s of[-1,1])F.windowAt(s*w*.27,h-2.5,.86,1.35,false)});B.add(J,p.x,base,p.z,p.yaw);if(R()<.5){const f=[],s=R()<.5?1:-1;for(let i=0;i<34;i++){const t=R(),c=[s*(w/2-.2-R()*1.7),h+.3-t*t*3.1,len/2+.16+R()*.12];spray(R,f,c,[c[0]*.8,c[1]-.5,c[2]-1.4],.5+R()*.35,1,.72+R()*.35)}B.add(f,p.x,base,p.z,p.yaw)}}}
 }
 lamp(x,y,z){this.items.push({t:'lamp',x,y,z,r:3.3})}
 awn(gap,o={}){this.aim(gap+5.6,.28);this.y+=o.dy||0;this.fwd(gap);this.mark();const l=5.6,y=this.y-.7;this.n++;this.fwd(l/2);const p=this.plat({kind:'tramp',x:this.x,z:this.z,y,hx:2.6,hz:l/2,b:y-.3,thin:1});p.fx={t:'awn',p,col:DYE[floor(this.r()*DYE.length)],gy:this.gy};this.fx.push(p.fx);
  for(let i=0;i<3;i++)this.pom(this.x,y+2.4+i*1.3,this.z);this.fwd(l/2);this.mark();return this}
 slide(len,drop,straight){if(!straight)this.aim(len,.24);this.mark();const y=this.y;this.fwd(len/2);this.n++;const p=this.plat({kind:'slide',x:this.x,z:this.z,y:y-drop/2,hx:2,hz:len/2,b:-1e3,thin:1,slope:drop/len});this.fx.push({t:'slide',p,len,drop,col:DYE[floor(this.r()*DYE.length)],gy:this.gy});
  for(let i=0;i<4;i++){const t=(i+.8)/4.6,[x,z]=this.at(0,len/2-len*t);this.pom(x,y-drop*t+1,z)}this.y-=drop;this.fwd(len/2);this.mark();return this}
 line(len,drop){this.aim(len,.65);const a=this.at(0,.5),ya=this.y+.3;this.mark(this.y+1);this.fwd(len);this.y-=drop;const b=this.at(0,-.8),yb=this.y+.5;this.n++;const l={a:[a[0],ya,a[1]],b:[b[0],yb,b[1]],len:hypot(b[0]-a[0],b[1]-a[1]),sag:1.1,seed:this.r()};this.lines.push(l);
  // pomegranates weave from side to side, so leaning in the basket pays
  const wy=this.r()<.5?1:-1,fx=(l.b[0]-l.a[0])/l.len,fz=(l.b[2]-l.a[2])/l.len,m=len>21?9:7;for(let i=1;i<m;i++){const q=linePt(l,i/m),w=sin(i/m*PI*2)*wy*1.65;this.pom(q[0]-fz*w,q[1]+.9+w*w*.16,q[2]+fx*w);this.items.at(-1).l=l}
  this.route.push([...linePt(l,.5)]);this.fx.push({t:'line',l});this.mark();return this}
 stone(gap,o={}){this.fwd(gap+1.5);this.turn(o.turn);const[x,z]=this.at((o.dx||0)*.65,0),wet=this.ground.water(x,z);this.y=wet===null?this.y+clamp(this.ground.raw(x,z)+.8-this.y,-1.4,1):wet+.5;this.n++;const p=this.plat({kind:'stone',x,z,y:this.y,hx:1.6,hz:1.6,b:-99,i:this.stones=(this.stones||0)+1});p.fx={t:'stone',p,gy:this.gy};this.fx.push(p.fx);this.route.push([x,this.y,z]);if(p.i%2)this.pom(x,this.y+1,z);this.fwd(1.5);return this}
 ring(adv,dh,o={}){this.fwd(adv);this.turn(o.turn);this.route.push([this.x,this.y+dh,this.z]);this.fx.push({t:'ring',x:this.x,y:this.y+dh+1,z:this.z,yaw:this.yaw});return this}
 wind(adv){this.fwd(adv);this.route.push([this.x,this.y,this.z]);this.fx.push({t:'wind',x:this.x,y:this.y-3,z:this.z,h:12});for(let i=0;i<4;i++)this.pom(this.x,this.y+2+i*2,this.z);this.fwd(1);return this}


 bush(x,y,z,s=1){const R=this.r,f=[];for(let i=0;i<34;i++){const a=R()*6.28,q=R()*.5,c=[cos(a)*q*s,(.15+R()*.75)*s,sin(a)*q*s];spray(R,f,c,[0,.3*s,0],(.5+R()*.3)*s,R()<.7?1:0,1.05+R()*.6)}this.bin().add(f,x,y,z)}
}
Object.assign(Builder.prototype,paths,parkWays,rides);
export const linePt=(l,t)=>[lerp(l.a[0],l.b[0],t),lerp(l.a[1],l.b[1],t)-l.sag*4*t*(1-t),lerp(l.a[2],l.b[2],t)];
// a place may be another one at another hour (`of`): the same way and the same houses
// the alleys of Nahlaot again, to roam in: no course and no clock. In the runs the cats are three and a half times as large as life, to be seen
// well on a phone; here (`small`) they are as large as real cats beside the doors and the people, and the camera comes as close
LEVELS.push({...LEVELS[1],name:'שיטוט בנחלאות',toy:'הולכים לאן שרוצים. קפיצה ליד קיר היא טיפוס',hard:0,of:1,roam:true,small:.3,people:16,at:[-40,790],size:70,build:b=>wander(b,{at:[140,245],far:88,start:[86,262]})});
export const placeOf=i=>LEVELS[i].of??i;
export function plan(n){const L=LEVELS[n],i=placeOf(n);L.lv=i;const b=new Builder(L,101+i*37);b.lv=i;L.build(b);let s=0;b.S=b.route.map((p,j)=>p.s=j?s+=hypot(p[0]-b.route[j-1][0],p[2]-b.route[j-1][2]):0);b.line=b.route.filter(p=>!p.around);b.course=course(b);return b}
