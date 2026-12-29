// The real Jerusalem of today: outlines of its buildings, streets, trees and walls from the open map (OpenStreetMap, Overture),
// and the true height of the ground. Everything is in metres: x to the east, z to the south.
import {towers,domes} from './oldcity.js';
import {knesset} from './park.js';
import {windmill} from './windmill.js';
import {karem} from './karem.js';
import {jaffa} from './jaffa.js';
import {market} from './market.js';
import {nahlaot} from './nahlaot.js';
import {sacher} from './sacher.js';
import {ramparts} from './walls.js';
import {moshe} from './moshe.js';
import {valley} from './valley.js';
import {scopus,campus} from './scopus.js';
import {zoo,gardens} from './zoo.js';
import * as T from './three.js';
import {U,M,NOISE,live,tex} from './gfx.js';
import {storefronts} from './storefront.js';
import {balconies} from './balcony.js';
const {sin,cos,PI,abs,min,max,hypot,floor,round,atan2,exp,sqrt}=Math,cl=(v,a=0,b=1)=>v<a?a:v>b?b:v,lerp=(a,b,t)=>a+(b-a)*t;
const rng=s=>()=>{s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};
const line=a=>{const o=[];let x=0,z=0;for(let i=0;i<a.length;i+=2){x+=a[i];z+=a[i+1];o.push([x/10,z/10])}return o};
export const CITY={lv:{}};
const get=async(n,k='json')=>{const r=await fetch('g/'+n);if(!r.ok)throw Error(n);return r[k]()},ints=t=>new Int16Array(Uint8Array.from(atob(t),c=>c.charCodeAt(0)).buffer);
export async function loadCity(){const[a,d,f]=await Promise.all([get('all.json'),get('dem.txt','text'),get('far.txt','text')]);const h=ints(d),n=a.near[3]**2;Object.assign(CITY,a,{hn:h.subarray(0,n),hf:h.subarray(n),fb:ints(f)})}
export async function loadPlace(i){if(!CITY.lv[i]){const d=await get(`c${i}.json`);d.b=d.b.map(([k,h,s,r,...hip])=>({k,h:h/10,s,p:line(r),hip:hip.map(([a,b,...q])=>[a/10,b/10,...q.map(line)])}));const pts=a=>{const o=[];for(let i=0;i<a.length;i+=2)o.push([a[i]/10,a[i+1]/10]);return o};for(const n in d.own)d.own[n]=line(d.own[n]);d.water=(d.water||[]).map(line);if(d.garden)d.garden=line(d.garden);if(d.palms)d.palms=line(d.palms);d.isles=(d.isles||[]).map(line);d.streams=(d.streams||[]).map(pts);d.paths=(d.paths||[]).map(pts);d.tracks=(d.tracks||[]).map(pts);if(d.hills)HILLS.push([d.hills.h,d.hills.grid]);CITY.lv[i]=d}return CITY.lv[i]}
const grid=(h,[cx,cz,half,n],x,z)=>{const u=cl((x-cx+half)/(2*half)*(n-1),0,n-1.001),v=cl((z-cz+half)/(2*half)*(n-1),0,n-1.001),i=floor(u),j=floor(v),a=u-i,b=v-j;return(lerp(lerp(h[j*n+i],h[j*n+i+1],a),lerp(h[(j+1)*n+i],h[(j+1)*n+i+1],a),b)+7000)/10};
// finer heights lie over the coarse ones, and fade into them at their edges
const HILLS=[];
export function dem(x,z){let y=grid(CITY.hf,CITY.far,x,z);const over=(h,g,soft)=>{const k=cl((g[2]-max(abs(x-g[0]),abs(z-g[1])))/soft);if(k>0)y=lerp(y,grid(h,g,x,z),k)};over(CITY.hn,CITY.near,300);for(const[h,g]of HILLS)over(h,g,120);return y}
// the ground under a route. It is the true one, eased by a metre or two where the path needs it
export class Ground{constructor(x,z,clear,waters=[],isles=[],level=[],steep=1){this.isles=isles;this.top=dem(x,z);this.clear=clear;this.steep=steep;this.level=[];this.level=level.map(([x,z,r])=>({x,z,r,y:this.raw(x,z)}));this.q=[];
  // a lake lies as high as the lower part of its shore
  this.waters=waters.map(p=>{const h=p.map(q=>this.raw(...q)).sort((a,b)=>a-b),xs=p.map(q=>q[0]),zs=p.map(q=>q[1]);return{p,y:h[floor(h.length*.3)],x0:min(...xs)-12,x1:max(...xs)+12,z0:min(...zs)-12,z1:max(...zs)+12}})}
 // the height of the water at a place, or null on dry land
 water(x,z){if(this.isle(x,z))return null;for(const w of this.waters)if(x>w.x0&&x<w.x1&&z>w.z0&&z<w.z1&&inside(w.p,x,z))return w.y;return null}
 // the point of a shore next to this one, if it is not further than r: the ground is cut along the water
 shore(x,z,r){let o=[x,z,1e9];for(const w of this.waters)if(x>w.x0&&x<w.x1&&z>w.z0&&z<w.z1)for(const p of[w.p,...this.isles])for(let i=0;i<p.length;i++){const[a,b]=p[i],[c,e]=p[(i+1)%p.length],k=cl(((x-a)*(c-a)+(z-b)*(e-b))/((c-a)**2+(e-b)**2||1)),X=a+(c-a)*k,Z=b+(e-b)*k,d=hypot(X-x,Z-z);if(d<r){r=d;o=[X,Z,w.y-.08]}}return o}
 isle(x,z){return this.isles.find(p=>inside(p,x,z))}
 // what a path is built above: the water or the land
 base(x,z){return this.water(x,z)??this.raw(x,z)}
 // the hill as it is (lower where a true slope is too steep to run down: `steep` under 1), made level under the large buildings that stand on terraces
 raw(x,z){let y=(dem(x,z)-this.top)*this.steep-this.clear;for(const q of this.level){const d=hypot(x-q.x,z-q.z);if(d<q.r+20){const k=cl((q.r+20-d)/20);y=lerp(y,q.y,k*k*(3-2*k))}}return y}
 pin(x,z,y){this.q.push([x,z,y-this.raw(x,z)])}
 at(x,z){let y=this.land(x,z);for(const w of this.waters)if(x>w.x0&&x<w.x1&&z>w.z0&&z<w.z1){const d=polyIn(w.p,x,z);if(inside(w.p,x,z)){const i=this.isle(x,z);return i?w.y+.2+min(1.1,polyIn(i,x,z)*.3):w.y-.15-min(1.6,d*.3)}if(d<12)y=lerp(max(w.y+.1+d*.05,min(y,w.y+.3+d*.45)),y,cl(d/12))}return y}
 land(x,z){let s=0,w=1e-9,d=1e9;for(const q of this.q){const e=(q[0]-x)**2+(q[1]-z)**2;if(e>8100)continue;if(e<d)d=e;const k=exp(-e/200)+1e-7;w+=k;s+=k*q[2]}const f=cl((90-sqrt(d))/70);return this.raw(x,z)+s/w*f*f*(3-2*f)}}
export const inside=(p,x,z)=>{let c=false;for(let i=0,j=p.length-1;i<p.length;j=i++)if(p[i][1]>z!==p[j][1]>z&&x<(p[j][0]-p[i][0])*(z-p[i][1])/(p[j][1]-p[i][1])+p[i][0])c=!c;return c};
const segD=(x,z,a,b)=>{const X=b[0]-a[0],Z=b[1]-a[1],t=cl(((x-a[0])*X+(z-a[1])*Z)/(X*X+Z*Z||1));return hypot(x-a[0]-X*t,z-a[1]-Z*t)};
const polyD=(p,x,z)=>{if(inside(p,x,z))return 0;let d=1e9;for(let i=0;i<p.length;i++)d=min(d,segD(x,z,p[i],p[(i+1)%p.length]));return d};

// ---------- a wall of Jerusalem stone with real windows: drawn by the light, not by more triangles ----------
const facade=(()=>{let m;return()=>{if(m)return m;m=new T.MeshStandardMaterial({map:tex('block'),normalMap:tex('block_n',false),normalScale:new T.Vector2(.9,.9),roughness:.92,vertexColors:true,side:T.DoubleSide,envMapIntensity:1});
 m.onBeforeCompile=s=>{s.vertexShader='attribute vec4 wa;flat varying vec4 vWa;varying vec2 vUm;\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvWa=wa;vUm=uv*3.;');
  s.fragmentShader='uniform float uLit;flat varying vec4 vWa;varying vec2 vUm;float gG=0.,gF=0.,gE=0.;\n'+s.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
  {float L=vWa.x,H=vWa.y,sd=vWa.z;if(L>2.2&&H>2.4&&vWa.w>-.5){float n=max(1.,floor(L/(2.7+fract(sd*.37)*.9)+.3)),cw=L/n,fl=max(1.,floor(H/3.15+.25)),fh=H/fl;vec2 q=vec2(vUm.x/cw,vUm.y/fh),id=floor(q),f=(fract(q)-.5)*vec2(cw,fh);
   float r1=n21(id+sd*1.7),r2=n21(id*1.3+sd+5.),r3=n21(id*2.1+sd*.7+9.),r4=n21(id+sd*3.1+17.),sr=n21(vec2(sd,3.));bool shop=vWa.w>.5&&id.y<.5;
   float has=step(shop?.12:.16,r1)*step(0.,q.y)*step(q.y,fl);vec2 ws=shop?vec2(min(1.25,cw*.4),1.18):vec2(min(.44+.14*sr+.2*step(.85,r2),cw*.36),.62+.1*sr);f.y+=shop?.25:-.08;
   if(!shop&&id.y<.5&&r4<.22){ws=vec2(.5,1.05);f.y+=.35;}
   float px=max(fwidth(vUm.x),fwidth(vUm.y)),aa=max(px*1.2,.008);float bowed=(!shop&&fract(sd*.173)>.62)?.26*(1.-pow(abs(f.x)/ws.x,2.)):0.;
   vec2 d2=vec2(abs(f.x)-ws.x,abs(f.y-bowed*.5*step(0.,f.y))-ws.y-bowed*.5*step(0.,f.y));float d=max(d2.x,d2.y);
   float open=smoothstep(aa,-aa,d)*has,trim=smoothstep(aa,-aa,d-.15)*has*(1.-open);float sill=smoothstep(aa,-aa,max(abs(f.x)-ws.x-.2,abs(f.y+ws.y+.09)-.07))*has*(shop?0.:1.);
   float fine=smoothstep(.09,.02,px);
   // stains under the sill, and shade under it
   diffuseColor.rgb*=1.-.3*has*smoothstep(ws.x+.15,ws.x-.1,abs(f.x))*smoothstep(-ws.y-1.3,-ws.y-.1,f.y)*step(f.y,-ws.y-.12)*(.4+.6*vn(vUm*vec2(5.,.7)));
   diffuseColor.rgb=mix(diffuseColor.rgb,diffuseColor.rgb/max(.35,dot(diffuseColor.rgb,vec3(.34)))*.62*vec3(1.,.96,.88),max(trim*.75,sill));gF=max(trim,sill);
   vec2 p=f/ws;float bl=r3<.3?1.:r3<.72?fract(r3*7.3)*.8:.04;vec3 c;float slat=.5+.5*sin(f.y*(shop?52.:92.));
   if(shop){vec3 pc=r2<.25?vec3(.22,.36,.38):r2<.45?vec3(.42,.44,.45):r2<.65?vec3(.34,.13,.09):r2<.8?vec3(.16,.27,.17):vec3(.5,.47,.4);c=pc*mix(.8,.62+.4*slat,fine);c*=.8+.3*vn(vUm*1.3+sd);gF=max(gF,open);
    // the market's shutters: most of them carry a painted face, no two the same
    if(vWa.w>1.5&&fract(r1*9.7)<.7){float a=fract(r2*17.3),b=fract(r3*23.1),e=fract(r4*31.7),k=max(px*1.5,.012);vec2 u=vec2(p.x*ws.x/ws.y,p.y);
     #define EL(x,y,w,h) smoothstep(k,-k,(length((u-vec2(x,y))/vec2(w,h))-1.)*min(w,h))
     vec3 g1=.52+.33*cos(6.28*(a+vec3(0.,.33,.67))),g2=.5+.3*cos(6.28*(a+.28+vec3(0.,.33,.67))),skin=mix(vec3(.75,.5,.34),vec3(.4,.24,.15),b),hair=e<.3?vec3(.75,.73,.7):e<.7?vec3(.05,.04,.04):vec3(.3,.15,.07);
     vec3 t=mix(g1,g2,smoothstep(.35,.65,vn(u*vec2(2.2,4.)+sd)));t=mix(t,g2*.35,EL(0.,-1.12,.95,.62));t=mix(t,hair,EL(0.,.24,.45,.5));t=mix(t,skin*.8,EL(0.,-.45,.17,.3));t=mix(t,skin,EL(0.,.1,.35,.46));
     t=mix(t,skin*.55,EL(.2,.05,.1,.34)*.5);if(b<.55)t=mix(t,hair,EL(0.,-.32,.34,.34+.2*a)*smoothstep(.02,-.06,u.y+.05-abs(u.x)*.9));
     t=mix(t,vec3(.72),max(EL(-.14,.16,.062,.036),EL(.14,.16,.062,.036)));t=mix(t,vec3(.02),max(EL(-.14,.165,.032,.034),EL(.14,.165,.032,.034)));t=mix(t,vec3(.45,.1,.08),EL(0.,-.16,.12,.03));
     if(a<.45){float s=min(abs(length(u-vec2(-.15,.16))-.11),abs(length(u-vec2(.15,.16))-.11));t=mix(t,vec3(.02),smoothstep(.025+k,.025-k,s));}
     if(e>.55){t=mix(t,g2*.25,EL(0.,.55,.42,.22));t=mix(t,g2*.2,EL(0.,.42,.62,.06));}
     c=t*t*mix(.9,.72+.3*slat,fine);}}
   else if(p.y>1.-2.*bl){c=(r4<.6?vec3(.63,.6,.54):r4<.8?vec3(.42,.36,.29):vec3(.3,.36,.33))*mix(.86,.68+.32*slat,fine);gF=max(gF,open);}
   else{float fr=max(smoothstep(.07,.04,abs(p.x)),max(smoothstep(.86,.9,abs(p.x)),smoothstep(.9,.94,abs(p.y))));c=mix(vec3(.018,.024,.03),vec3(.6,.6,.58),fr*mix(.45,1.,fine));gG=open*(1.-fr);float in_=.5+.5*vn(vUm*1.6+id*7.);gE=gG*step(.86,r4)*in_;}
   // the wall is thick: the frame stands deep in it, under the shade of the stone
   float dep=smoothstep(.5,.0,(ws.y+bowed-f.y))*.6+smoothstep(.2,.0,ws.x-abs(f.x))*.35;c*=1.-min(.8,dep);
   if(r2>.78&&!shop&&fine>.0){float b=max(smoothstep(.022,.012,abs(fract(f.x*7.)-.5)/7.),smoothstep(.02,.012,abs(fract(f.y*2.2)-.5)/2.2));c=mix(c,vec3(.03),b*fine*.85);gG*=1.-b*fine;}
   diffuseColor.rgb=mix(diffuseColor.rgb,c,open);}
   diffuseColor.rgb*=mix(.62,1.,smoothstep(-.4,2.4,vUm.y));}`)
  .replace('#include <roughnessmap_fragment>','#include <roughnessmap_fragment>\nroughnessFactor=mix(roughnessFactor,.07,gG);roughnessFactor=mix(roughnessFactor,.7,gF);')
  .replace('#include <normal_fragment_maps>','#include <normal_fragment_maps>\nnormal=normalize(mix(normal,nonPerturbedNormal,max(gG,gF)));')
  .replace('#include <emissivemap_fragment>','#include <emissivemap_fragment>\ntotalEmissiveRadiance+=vec3(1.,.58,.24)*gE*uLit;')};
 live(m,'stone');m.customProgramCacheKey=()=>'facade';return m}})();
const roofM=(n,k,o={})=>{const m=new T.MeshStandardMaterial({map:tex(n),normalMap:tex(n+'_n',false),normalScale:new T.Vector2(k,k),vertexColors:true,side:T.DoubleSide,roughness:.9,...o});return live(m,'stone')};
let RT,RF;const tileM=()=>RT||(RT=roofM('rtile',1.1,{roughness:.8})),flatM=()=>RF||(RF=roofM('roof',.7));

class Mesh3{constructor(){this.p=[];this.n=[];this.u=[];this.c=[];this.w=[]}
 v(x,y,z,nx,ny,nz,u,v,c,w){this.p.push(x,y,z);this.n.push(nx,ny,nz);this.u.push(u,v);this.c.push(c[0],c[1],c[2]);if(w)this.w.push(...w)}
 quad(a,b,y0,y1,y2,y3,c,w,v0=0,up=3){const l=hypot(b[0]-a[0],b[1]-a[1])||1,nx=-(b[1]-a[1])/l,nz=(b[0]-a[0])/l;const V=(q,y,u,v)=>this.v(q[0],y,q[1],nx,0,nz,u/3,v/3,c,w);V(a,y0,0,v0);V(b,y1,l,v0);V(b,y2,l,up);V(a,y0,0,v0);V(b,y2,l,up);V(a,y3,0,up)}
 mesh(m){const P=this.p,N=this.n,sw=(a,k,i)=>{for(let j=0;j<k;j++){const x=(i+1)*k+j,y=x+k,t=a[x];a[x]=a[y];a[y]=t}};for(let i=0;i<P.length/3;i+=3){const o=i*3,a=P[o+3]-P[o],b=P[o+4]-P[o+1],c=P[o+5]-P[o+2],d=P[o+6]-P[o],e=P[o+7]-P[o+1],f=P[o+8]-P[o+2];if((b*f-c*e)*N[o]+(c*d-a*f)*N[o+1]+(a*e-b*d)*N[o+2]<0){sw(P,3,i);sw(N,3,i);sw(this.u,2,i);sw(this.c,3,i);if(this.w.length)sw(this.w,4,i)}}
  const g=new T.BufferGeometry,F=(n,a,k)=>g.setAttribute(n,new T.Float32BufferAttribute(a,k));F('position',this.p,3);F('normal',this.n,3);F('uv',this.u,2);F('color',this.c,3);if(this.w.length)F('wa',this.w,4);const q=new T.Mesh(g,m);q.castShadow=q.receiveShadow=true;return q}}
const lin=h=>{const c=new T.Color(h);return[c.r,c.g,c.b]},STONES=[0xf6ead2,0xf0e2c4,0xfaf0de,0xead9b8,0xf3e4cc,0xe4d4b6].map(lin),ROOFS=[0xffffff,0xf6f6f4,0xe4e4e2,0xc9c8c6,0xf0eee8,0xb4b3b1].map(lin),TILES=[0xffffff,0xf3dfd2,0xffe9dc,0xe6cfc4].map(lin);
const tri=p=>T.ShapeUtils.triangulateShape(p.map(q=>new T.Vector2(q[0],q[1])),[]);
const inset=(p,d)=>p.map((q,i)=>{const a=p[(i+p.length-1)%p.length],b=p[(i+1)%p.length],l1=hypot(q[0]-a[0],q[1]-a[1])||1,l2=hypot(b[0]-q[0],b[1]-q[1])||1,n1=[-(q[1]-a[1])/l1,(q[0]-a[0])/l1],n2=[-(b[1]-q[1])/l2,(b[0]-q[0])/l2],k=min(2.2,1/max(.3,(1+n1[0]*n2[0]+n1[1]*n2[1])));return[q[0]+(n1[0]+n2[0])*d*k,q[1]+(n1[1]+n2[1])*d*k]});

// the top of a tiled roof: four corners meet in a ridge, any other shape in a point
const ridge=(o,y0,top)=>{const P=o.map(([x,z])=>[x,y0,z]),n=P.length,PITCH=.48;let y1=top;const mid=(a,b,t=.5)=>[lerp(a[0],b[0],t),y1,lerp(a[2],b[2],t)];
 if(n!==4){const c=[0,2].map(k=>P.reduce((s,q)=>s+q[k],0)/n);y1=min(top,y0+PITCH*min(...P.map(q=>hypot(q[0]-c[0],q[2]-c[1]))));return P.map((q,i)=>[q,P[(i+1)%n],[c[0],y1,c[1]]])}
 const l=(a,b)=>hypot(a[0]-b[0],a[2]-b[2]),s=l(P[0],P[1])<l(P[1],P[2])?0:1,[a,b,c,d]=[0,1,2,3].map(i=>P[(i+s)%4]);y1=min(top,y0+PITCH*l(a,b)/2);const A=mid(a,b),B=mid(c,d),k=min(.5,l(a,b)/2/(l(A,B)||1)),E=mid(A,B,k),F=mid(B,A,k);
 return[[a,b,E],[b,c,F],[b,F,E],[c,d,F],[d,a,E],[d,E,F]]};

// ---------- the neighbourhood itself ----------
// buildings made by hand: `own` in the data of a place holds their true outlines, `put` where other things stand
const BY_LEVEL={0:market,1:nahlaot,2:ramparts,3:valley,4:jaffa,5:moshe,6:karem,8:campus,9:sacher,10:gardens};
export function buildCity(b,D,parts,Bins,shuk,lv,MODEL){const g=new T.Group,G=b.ground,R=rng(77),roofs=[],cells={},wide={},span=cl(200*sqrt(1500/D.b.length),200,600),tight={},cell=(x,z)=>{const k=floor(x/span)+','+floor(z/span);return cells[k]||(cells[k]={f:new Mesh3,r:new Mesh3,t:new Mesh3,b:new Bins})};
 // where the path goes: houses under it stay low enough for the cat, and those beside it do not hide the view
 const way=[],free=!!b.streets;for(const p of b.plats){if(free||p.kind==='crate'||p.kind==='dome'||p.kind==='deck')continue;if(p.train)continue;const cap=p.kind==='hall'||p.hall?.55:p.guard?2.4:p.kind==='slide'?1.4:1.15,nz=max(1,Math.ceil(p.hz/1.5));for(let i=-nz;i<=nz;i++)for(const s of[-1,0,1]){const lx=s*p.hx,lz=i/nz*p.hz;way.push([p.x+lx*p.c+lz*p.s,p.z-lx*p.s+lz*p.c,p.y+p.slope*lz,cap])}}
 // nothing stands on the way of a train, and the houses beside it keep their height: the street is a canyon
 for(const t of b.trains||[])for(let s=t.rear;s<t.last;s+=2){const p=t.track.place(s);for(const lx of[-1.5,0,1.5])way.push([p.x+lx*p.c,p.z-lx*p.s,p.y+3.5,4.5,true])}
 for(const l of b.lines)for(let i=0;i<=16;i++){const t=i/16;way.push([lerp(l.a[0],l.b[0],t),lerp(l.a[2],l.b[2],t),lerp(l.a[1],l.b[1],t)-l.sag*4*t*(1-t),1.6])}
 // where the cat roams freely every house keeps its own height
 for(const[x,z,y]of b.streets||[])way.push([x,z,y,0,true]);
 if(!free)for(let i=0;i<b.route.length-1;i++){const[a,c]=[b.route[i],b.route[i+1]],l=hypot(c[0]-a[0],c[2]-a[2]);if(l<7)for(let t=.2;t<1;t+=.2)way.push([lerp(a[0],c[0],t),lerp(a[2],c[2],t),min(a[1],c[1]),1.15])}
 const wd=(x,z)=>{let d=1e9;for(const q of way){const e=(q[0]-x)**2+(q[1]-z)**2;if(e<d)d=e}return sqrt(d)};
 for(const e of D.b){const p=e.p;let cx=0,cz=0,r=0;for(const q of p){cx+=q[0];cz+=q[1]}cx/=p.length;cz/=p.length;for(const q of p)r=max(r,hypot(q[0]-cx,q[1]-cz));let lo=1e9,mid=0;for(const q of p){const h=G.at(q[0],q[1]);lo=min(lo,h);mid+=h/p.length}
  let top=max(mid,lo+.5)+e.h,cap=1e9,near=1e9,touch=false;for(const q of way){const d0=hypot(q[0]-cx,q[1]-cz)-r;if(d0>16)continue;const d=polyD(p,q[0],q[1]);near=min(near,d);if(d<.35){touch=!q[4];cap=min(cap,q[2]-q[3])}else if(q[4])continue;else if(d<7)cap=min(cap,q[2]+.4+d*.25);else if(d<14)cap=min(cap,q[2]+4)}
  const far=near>1e8?wd(cx,cz)-r:near,cut=top>cap;if(cut)top=cap;if(top<lo+2.1)continue;const q=rng(e.s*31+round(cx)),st=STONES[floor(q()*6)],k=e.k===1&&!cut?1:e.k===2&&!touch?2:0,c=cell(cx,cz),H=top-lo,shop=lv===0&&cz>-130&&cz<120&&cx>-60&&cx<60?(cz>-99&&cz<102?2:1):(lv===0&&q()<.25||lv===4&&near<60)?1:0;
  const n=p.length,para=k!==1&&far<150?(touch?.12:free?.25+q()*.2:.55+q()*.35):0,sd=floor(q()*997)/7,tint=e.k===4?lin(0xf4efe4):st.map(v=>v*(.86+.16*q()));
  for(let i=0;i<n;i++){const a=p[i],d=p[(i+1)%n],l=hypot(a[0]-d[0],a[1]-d[1]);if(l<.05)continue;c.f.quad(d,a,lo-1,lo-1,top+para,top+para,tint,[l,H,sd+i*1.31,shop],-1,H+para)}
  // uv starts a metre under the street, so lift it
  const tris=[];
  if(k===1){const tt=TILES[floor(q()*4)];for(const[z0,z1,o,...holes]of e.hip){const pts=[...o,...holes.flat()],ho=holes.map(h=>h.map(v=>new T.Vector2(...v))),ts=T.ShapeUtils.triangulateShape(o.map(v=>new T.Vector2(...v)),ho);for(const t of ts){const P=t.map(i=>[pts[i][0],top+(i<o.length?z0:z1),pts[i][1]]);if(holes.length)tris.push(P)}if(!holes.length)tris.push(...ridge(o,top+z0,top+z1))}for(const P of tris)tile(c.t,P,tt);eaves(c.t,p,top,tt)}
  else{const rt=ROOFS[floor(q()*6)],I=para?inset(p,.24):p;for(const t of tri(p))for(const i of t)c.r.v(p[i][0],top,p[i][1],0,1,0,p[i][0]/3.4,p[i][1]/3.4,rt);if(para){for(let i=0;i<n;i++){const j=(i+1)%n,A=p[i],B=p[j],C=I[j],E=I[i],y=top+para,V=(a,h)=>c.r.v(a[0],h,a[1],0,1,0,a[0]/3.4,a[1]/3.4,st);V(A,y);V(C,y);V(B,y);V(A,y);V(E,y);V(C,y);c.f.quad(I[i],I[j],top-.02,top-.02,y,y,tint,[.1,.5,0,0],0,para)}}
   if(k===2){const rr=cl(r*.42,1.6,4.2),[n,m]=far<45?[20,9]:far<130?[14,6]:[9,4];if(inside(p,cx,cz)){c.b.geo(new T.SphereGeometry(rr,n,m,0,2*PI,0,PI/2),new T.Matrix4().makeTranslation(cx,top+.35,cz),0xece4d4,'plaster');c.b.geo(new T.CylinderGeometry(rr+.12,rr+.12,.5,n),new T.Matrix4().makeTranslation(cx,top+.2,cz),0xe0d2b6,'plaster')}}
   roofs.push({p,y:top,cx,cz,r,lo});
   if(far<240&&r>3.6&&e.k!==3){const N=k===2?1:min(touch?14:7,1+floor(r/(touch?2.2:3)));for(let i=0,t=0;i<N&&t<(touch?70:30);t++){const x=cx+(q()-.5)*r*1.5,z=cz+(q()-.5)*r*1.5;if(!inside(p,x,z)||polyIn(p,x,z)<1.3||k===2&&hypot(x-cx,z-cz)<5)continue;const dw=touch?wd(x,z):99;if(dw<6.5)continue;i++;const w=q(),kd=w<.42?'boiler':w<.52?'dish':w<.62?'ac':w<.7?'tank':w<.8?'laundry':w<.89?'mast':w<.95||touch?'light':'hut',yw=w<.42?PI+(q()-.5)*.5:q()*6.3,nr=(touch?dw:far)<40,to=nr?tight:wide;(to[kd]||(to[kd]=[])).push([x,top,z,yw,touch?dw:far]);if(touch||free)b.fx.push({t:'solid',x,y:top,z,r:kd==='mast'?.15:kd==='dish'?.45:.95})}}}
  if(free)(b.houses||=[]).push({p,y:k===2?top+9:top,para,cx,cz,r,lo,tris:k===1?tris:null}); // a dome is not for climbing
 }
 // the house at the end of the way
 if(b.house){const{p,y}=b.house,c=cell(...p[0]),t=lin(0xfff2dc),o=inset(p,0);for(let i=0;i<4;i++){const l=hypot(p[i][0]-p[(i+1)%4][0],p[i][1]-p[(i+1)%4][1]);c.f.quad(p[(i+1)%4],p[i],y,y,y+3.3,y+3.3,t,[l,3.3,31.7+i,i===2?-1:0],0,3.3)}
  const m=q=>[(p[q][0]+p[q+1][0])/2,(p[q][1]+p[q+1][1])/2],A=[(p[0][0]+p[3][0])/2,(p[0][1]+p[3][1])/2],B=m(1),R1=[lerp(A[0],B[0],.32),y+5,lerp(A[1],B[1],.32)],R2=[lerp(A[0],B[0],.68),y+5,lerp(A[1],B[1],.68)],P=p.map(q=>[q[0],y+3.3,q[1]]),w=[1,1,1];tile(c.t,[P[0],P[1],R2],w);tile(c.t,[P[0],R2,R1],w);tile(c.t,[P[1],P[2],R2],w);tile(c.t,[P[2],P[3],R1],w);tile(c.t,[P[2],R1,R2],w);tile(c.t,[P[3],P[0],R1],w);eaves(c.t,p,y+3.3,w)}
 b.way=way;b.realRoofs=roofs;b.balconies=balconies(roofs.filter(o=>o.r<40),way,(x,z)=>cell(x,z).b,R);
 const tracks=[...new Set((b.trains||[]).map(t=>t.track))];b.tables=[];if(tracks.length){const loose=new Bins(b.scatter),front=storefronts(roofs.filter(o=>o.r<60),tracks,(x,z)=>cell(x,z).b,(x,z)=>G.at(x,z),(...m)=>loose.model(...m),rng(lv*13+5));b.tables=front.tables;if(front.mesh)g.add(front.mesh)}
 // everything that stands on roofs, copied many times
 const K=stuff(Bins,shuk);for(const id in cells){const c=cells[id];if(c.f.p.length)g.add(c.f.mesh(facade()));if(c.r.p.length)g.add(c.r.mesh(flatM()));if(c.t.p.length)g.add(c.t.mesh(tileM()));if(Object.keys(c.b.g).length)g.add(c.b.mesh());
  }
 for(const k in tight)for(const q of tight[k])b.scatter.put('roof '+k,K[k][0],new T.Matrix4().makeRotationY(q[3]).setPosition(q[0],q[1],q[2]),undefined,K[k][1]);
 for(const k in wide)g.add(...b.scatter.grow(K[k][1],wide[k].map(q=>new T.Matrix4().makeRotationY(q[3]).setPosition(q[0],q[1],q[2])),{shadow:false}));
 g.add(...ground(G,D,lv),...trees(b,D,G,wd,parts,Bins,roofs),...cars(b,D,G,wd,MODEL));walls(g,b,G,Bins,wd);{const own=new Bins,at=(x,z)=>G.at(x,z);if(D.yards)zoo(own,D.yards,at);const made=BY_LEVEL[lv];if(made)made(own,at,{...D.own,...D.put});g.add(own.mesh(M))}return g}
export const polyIn=(p,x,z)=>{let d=1e9;for(let i=0;i<p.length;i++)d=min(d,segD(x,z,p[i],p[(i+1)%p.length]));return d};
function tile(m,P,c){let[a,b,d]=P,u=[b[0]-a[0],b[1]-a[1],b[2]-a[2]],v=[d[0]-a[0],d[1]-a[1],d[2]-a[2]],n=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]],l=hypot(...n);if(l<1e-6)return;n=n.map(q=>q/l);if(n[1]<0)n=n.map(q=>-q);const h=hypot(n[0],n[2]),dx=h>.05?n[0]/h:0,dz=h>.05?n[2]/h:1;for(const q of P)m.v(...q,...n,(q[0]*dz-q[2]*dx)/2.3,-(q[0]*dx+q[2]*dz)/2.3*1.09,c)}
function eaves(m,p,y,c){const o=inset(p,-.42),n=p.length;for(let i=0;i<n;i++){const j=(i+1)%n,A=[p[i][0],y,p[i][1]],B=[p[j][0],y,p[j][1]],C=[o[j][0],y-.2,o[j][1]],D=[o[i][0],y-.2,o[i][1]];tile(m,[A,C,B],c);tile(m,[A,D,C],c)}}
let ST;function stuff(Bins,shuk){if(ST)return ST;const grab=b=>b.mesh().children.map(m=>[m.geometry,m.material]);for(const _ of[0]){const B=()=>new Bins,b=B(),d=B(),a=B(),h=B(),bl=B(),dl=B(),al=B(),tk=B(),tl=B();shuk.tank(tk,0,0,0,0);tl.geo(new T.CylinderGeometry(.55,.55,1.3,9),new T.Matrix4().makeTranslation(0,.95,0),0x25282b,'plain');shuk.boiler(b,0,0,0,0);shuk.dish(d,0,0,0,0);shuk.acUnit(a,0,0,0,0);const ln=B(),ms=B(),lnl=B(),msl=B(),sk=B();const X=(q,w,H,l,m,c,n='plain')=>q.geo(new T.BoxGeometry(w,H,l),m,c,n),Q=(x,y,z,rx=0)=>new T.Matrix4().makeRotationX(rx).setPosition(x,y,z);
  bl.geo(new T.CylinderGeometry(.3,.3,1.3,8),new T.Matrix4().makeRotationZ(PI/2).setPosition(0,1.42,-.45),0xf7f7f3,'plain');X(bl,1.1,.06,1.7,Q(0,.8,.4,.62),0x16263e);X(bl,.8,1.1,.05,Q(0,.55,-.45),0x8f979c);
  dl.geo(new T.SphereGeometry(.62,7,2,0,2*PI,0,.72),new T.Matrix4().makeRotationX(PI/2-.5).setPosition(0,1.1,-.42),0xe9ebe8,'plain');X(al,.95,.75,.36,Q(0,.4,0),0xeceeea);
  X(h,2.6,2.4,3,Q(0,1.2,0),0xeadfc8,'plaster');X(h,2.9,.16,3.3,Q(0,2.45,0),0xf1ead9,'plaster');X(h,.9,1.9,.06,Q(.3,.95,1.52),0x5c6a70);
  // washing on a line, an aerial, a skylight
  for(const s of[-1,1]){X(ln,.06,1.75,.06,Q(s*1.9,.87,0),0x80858a);X(ln,.05,.05,.7,Q(s*1.9,1.7,0),0x80858a)}for(const z of[-.3,.3]){X(ln,3.8,.015,.015,Q(0,1.71,z),0xd8d8d2);[[-1.3,.8,.95,0xf4f2ea],[-.35,.6,.62,0x4d7fa8],[.4,.5,.7,0xb8433a],[1.2,.85,.9,0xe9e3cf]].forEach(([x,w,H,c],i)=>X(ln,w,H,.02,Q(z>0?x:-x,1.7-H/2,z,.05*(i%2?1:-1)),z>0?c:[0xe8b04a,0xf6f4ee,0x5d8f7a,0xdfe6ea][i]))}
  // from afar: the washing of one line, and the aerial without its thin rods
  for(const s of[-1,1])X(lnl,.06,1.75,.06,Q(s*1.9,.87,0),0x80858a);[[-1.3,.8,.95,0xf4f2ea],[-.35,.6,.62,0x4d7fa8],[.4,.5,.7,0xb8433a],[1.2,.85,.9,0xe9e3cf]].forEach(([x,w,H,c])=>X(lnl,w,H,.04,Q(x,1.7-H/2,0),c));
  X(msl,.05,3.4,.05,Q(0,1.7,0),0x9aa0a3);X(msl,1.5,.03,.03,Q(0,3.2,0),0xb4babd);X(msl,.9,.025,.025,Q(0,2.7,0),0xb4babd);for(const x of[-.5,.1])X(msl,.03,.03,.6,Q(x,3.2,0),0xb4babd);
  X(ms,.05,3.4,.05,Q(0,1.7,0),0x9aa0a3);X(ms,1.5,.03,.03,Q(0,3.2,0),0xb4babd);for(let i=0;i<7;i++)X(ms,.02,.02,.75-i*.07,Q(-.65+i*.21,3.2,0),0xb4babd);X(ms,.9,.025,.025,Q(0,2.7,0),0xb4babd);for(let i=0;i<4;i++)X(ms,.02,.5,.02,Q(-.36+i*.24,2.7,0),0xb4babd);X(ms,.35,.12,.35,Q(0,.06,0),0xbdb5a5);
  X(sk,1.7,.45,1.2,Q(0,.22,0),0xe6dcc6,'plaster');X(sk,1.6,.05,1.1,Q(0,.5,0,.12),0x4a6272);for(const x of[-.8,0,.8])X(sk,.05,.08,1.2,Q(x,.52,0,.12),0xd9dcdc);
  for(const q of[b,d,a,h,bl,dl,al,ln,ms,lnl,msl,sk])for(const k in q.g)q.g[k].keep=1;const kp=q=>{const m=grab(q);m.forEach(([ge])=>ge.keep=true);return m};ST={boiler:[kp(b),kp(bl)],dish:[kp(d),kp(dl)],ac:[kp(a),kp(al)],tank:[kp(tk),kp(tl)],hut:[kp(h),kp(h)],laundry:[kp(ln),kp(lnl)],mast:[kp(ms),kp(msl)],light:[kp(sk),kp(sk)]}}return ST}

// ---------- streets: asphalt, stone paving and soil, painted from the map ----------
let GM;const gt={};
function ground(G,D,lv){const gl=D.guide,mx=(min(...gl.map(q=>q[0]))+max(...gl.map(q=>q[0])))/2,mz=(min(...gl.map(q=>q[1]))+max(...gl.map(q=>q[1])))/2,S=1100,n=G.waters.length?230:130,g=new T.PlaneGeometry(S,S,n,n).rotateX(-PI/2),P=g.attributes.position,u=g.attributes.uv,c=[];for(let i=0;i<P.count;i++){const[x,z,top]=G.shore(P.getX(i)+mx,P.getZ(i)+mz,S/n*.55);P.setXYZ(i,x,min(top,G.at(x,z)-.05)-cl((hypot(x-mx,z-mz)-440)/90)*3,z);u.setXY(i,x/3.6,z/3.6);c.push(1,1,1)}g.setAttribute('color',new T.Float32BufferAttribute(c,3));g.computeVertexNormals();
 const t=gt[lv]||(gt[lv]=(()=>{const q=new T.TextureLoader().load(`g/gr${lv}.webp`);q.flipY=false;q.anisotropy=4;return q})()),[x0,z0,w]=D.ground;
 if(!GM){GM=new T.MeshStandardMaterial({map:tex('dirt'),normalMap:tex('pave_n',false),normalScale:new T.Vector2(.5,.5),vertexColors:true,roughness:.93});GM.uf={gw:{value:0},gm:{value:t},gb:{value:new T.Vector3},ta:{value:tex('asph')},tp:{value:tex('pave')}};
  GM.onBeforeCompile=s=>{Object.assign(s.uniforms,GM.uf);s.fragmentShader='uniform sampler2D gm,ta,tp;uniform vec3 gb;uniform float gw;\n'+s.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
   {vec2 m=(vWP.xz-gb.xy)/gb.z;vec3 k=texture2D(gm,m).rgb;float lush=gw<0.?smoothstep(.92,.98,k.g):gw; // below zero: only the garden is green, where the paint is full
    float e=smoothstep(0.,.03,min(min(m.x,m.y),min(1.-m.x,1.-m.y)));k=mix(vec3(.25,.3,.45),k,e);k+=vec3(.0,.12,.1);k.g+=(.5-k.r)*.2*vn(vWP.xz*.3);k/=dot(k,vec3(1.));vec2 q=vWP.xz;
    vec3 so=diffuseColor.rgb*mix(vec3(.82,.72,.58),vec3(.4,.46,.24),smoothstep(.3,.7,fbm(q*.35)));so=mix(so,diffuseColor.rgb*mix(vec3(.27,.50,.13),vec3(.50,.60,.24),smoothstep(.42,.75,fbm(q*.05+7.)*.6+fbm(q*.6)*.4)),lush);vec3 as=texture2D(ta,q*.31).rgb*.62*(.8+.35*fbm(q*.23));vec3 pa=texture2D(tp,q*.42).rgb*vec3(.80,.86,.95)*(.8+.3*fbm(q*.17+3.));diffuseColor.rgb=so*k.g+as*k.r+pa*k.b;}`)};live(GM,'plain');GM.customProgramCacheKey=()=>'ground'}
 GM.uf.gm.value=t;GM.uf.gw.value=D.park?1:D.garden||D.lawn?-1:D.green||0;GM.uf.gb.value.set(x0,z0,w);return tiles(g,n,4).map(q=>{const m=new T.Mesh(q,GM);m.receiveShadow=true;return m})}
// a wide net of n by n squares, cut into k by k parts that share its points, so that what is out of sight is not drawn
function tiles(g,n,k){const I=g.index.array,P=g.attributes.position,out=[],v=new T.Vector3;for(let a=0;a<k;a++)for(let b=0;b<k;b++){const idx=[],box=new T.Box3;for(let z=floor(n*a/k);z<floor(n*(a+1)/k);z++)for(let x=floor(n*b/k);x<floor(n*(b+1)/k);x++)for(let i=0;i<6;i++){const p=I[(z*n+x)*6+i];idx.push(p);box.expandByPoint(v.fromBufferAttribute(P,p))}
 const q=new T.BufferGeometry;for(const s in g.attributes)q.setAttribute(s,g.attributes[s]);q.setIndex(idx);q.boundingBox=box;q.boundingSphere=box.getBoundingSphere(new T.Sphere);out.push(q)}return out}

function trees(b,D,G,wd,parts,Bins,roofs){const L={},o=[];for(let i=0;i<D.trees.length;i+=2){const x=D.trees[i]/10,z=D.trees[i+1]/10,d=wd(x,z);if(d<5||D.put?.pads?.some(q=>hypot(x-q[0],z-q[1])<q[2]+1)||roofs.some(q=>hypot(x-q.cx,z-q.cz)<q.r&&inside(q.p,x,z)))continue;const r=rng(i*7+3),k=D.palms&&inside(D.palms,x,z)?'palm':r()<.3?'cypress':r()<.55?'olive':'broad',f=d<26?1:0,s=f?1+floor(r()*2):1,id=[k,f,s].join();(L[id]||(L[id]=[])).push([x,G.at(x,z)-.1,z,r()*6.3,k==='cypress'?.9+r()*.6:.75+r()*.55])}
 const q=new T.Quaternion,Y=new T.Vector3(0,1,0);for(const id in L){const[k,f,s]=id.split(','),key='g'+k+f+s;const gs=CITY[key]||(CITY[key]=new Bins().add(parts.tree(k,+s,{cypress:8,olive:5,palm:9}[k]||7,f==='1')).mesh().children.map(m=>(m.geometry.keep=true,[m.geometry,m.material])));o.push(...b.scatter.grow(gs,L[id].map(t=>new T.Matrix4().compose(new T.Vector3(t[0],t[1],t[2]),q.setFromAxisAngle(Y,t[3]),new T.Vector3(t[4],t[4],t[4])))))}return o}

// ---------- parked cars ----------
let CG;function cars(b,D,G,wd,MODEL){if(!CG){const pr=[[-2.1,.32],[-2.12,.62],[-1.95,.86],[-1.12,.95],[-.45,1.42],[.72,1.46],[1.55,1.02],[2.05,.96],[2.12,.6],[2.08,.32]],ps=[],cs=[],ns=[],add=(P,c)=>{const u=new T.Vector3,v=new T.Vector3;for(const t of[[0,1,2],[0,2,3]]){const[a,b,d]=t.map(i=>new T.Vector3(...P[i]));u.subVectors(b,a).cross(v.subVectors(d,a)).normalize();for(const q of[a,b,d]){ps.push(q.x,q.y,q.z);ns.push(u.x,u.y,u.z);cs.push(...c)}}},W=y=>y>1?.66:.88,body=[1,1,1],glass=[.03,.035,.04];
   for(let i=0;i<pr.length-1;i++){const[a,A]=pr[i],[b,B]=pr[i+1],gl=i===3||i===5;add([[-W(A),A,a],[W(A),A,a],[W(B),B,b],[-W(B),B,b]].reverse(),gl?glass:body);for(const s of[-1,1]){const q=[[s*W(A),A,a],[s*W(B),B,b],[s*.88,min(B,.92),b],[s*.88,min(A,.92),a]],lo=[[s*.88,min(A,.92),a],[s*.88,min(B,.92),b],[s*.86,.3,b],[s*.86,.3,a]];add(s>0?q.reverse():q,glass);add(s>0?lo.reverse():lo,body)}}
   for(const s of[-1,1])for(const z of[-1.32,1.3])for(let i=0;i<10;i++){const a=i*PI/5,b=a+PI/5,x=s*.885;const q=[[x,.32,z],[x,.32+.32*sin(a),z+.32*cos(a)],[x,.32+.32*sin(b),z+.32*cos(b)],[x,.32,z]];add(s<0?q.reverse():q,[.02,.02,.02])}
   const g=new T.BufferGeometry;g.setAttribute('position',new T.Float32BufferAttribute(ps,3));g.setAttribute('normal',new T.Float32BufferAttribute(ns,3));g.setAttribute('color',new T.Float32BufferAttribute(cs,3));g.keep=true;CG=[g,live(new T.MeshStandardMaterial({vertexColors:true,roughness:.22,metalness:.25,side:T.DoubleSide,envMapIntensity:1.2}),'plain')]}
 const L=[];for(let i=0;i<D.cars.length;i+=3){const x=D.cars[i]/10,z=D.cars[i+1]/10;const d=wd(x,z);if(d>7)L.push([x,G.at(x,z),z,D.cars[i+2]/100,d<17?1:0])}const P=[0xe9e9e6,0xf2f2f0,0xb9bdc0,0x7d8286,0x33373b,0x1d2023,0x7a1f1c,0x27405f].map(h=>new T.Color(h)),at=q=>new T.Matrix4().makeRotationY(q[3]).setPosition(q[0],q[1],q[2]);
 return[0,1].flatMap(near=>{const Q=L.filter(q=>q[4]===near);return Q.length?b.scatter.grow([[near?MODEL.car.body:CG[0],CG[1]]],Q.map(at),{colors:Q.map((q,i)=>P[abs(i*5+round(q[0]))%8].toArray())}):[]})}

// ---------- the walls of the Old City, the light rail's track ----------
function walls(g,b,G,Bins,wd){const guide=CITY.lv[b.lv].guide,mx=guide[0][0],mz=guide[0][1];let B=null,n=0;for(const w of CITY.walls){const l=line(w).slice(0,-1);for(let i=0;i<l.length-1;i++){const[ax,az]=l[i],[bx,bz]=l[i+1],L=hypot(bx-ax,bz-az),k=max(1,round(L/12));if(L<.5)continue;for(let j=0;j<k;j++){const t0=j/k,t1=(j+1)/k,x=lerp(ax,bx,(t0+t1)/2),z=lerp(az,bz,(t0+t1)/2),d=hypot(x-mx,z-mz);if(d>1500||wd(x,z)<8)continue;if(!B||n++%60===0){if(B)g.add(B.mesh());B=new Bins}const yaw=atan2(bx-ax,bz-az)+PI/2,y=d<600?G.at(x,z):G.raw(x,z),len=L/k+.05,h=12,Q=(x0,y0,z0)=>new T.Matrix4().makeRotationY(yaw-PI/2).multiply(new T.Matrix4().makeTranslation(z0,y0,x0)).setPosition(0,0,0);
     const bx3=(cx,cy,cz,w,H,D,c,mm)=>{const m=new T.Matrix4().makeRotationY(yaw).multiply(new T.Matrix4().makeTranslation(cx,cy,cz));m.elements[12]+=x;m.elements[13]+=y;m.elements[14]+=z;B.geo(new T.BoxGeometry(w,H,D),m,c,mm)};bx3(0,h/2-2,0,len,h+4,2.4,0xe2d0a8,'ashlar');if(d<700)for(let q=0;q<round(len/1.8);q++)bx3((q+.5)*len/round(len/1.8)-len/2,h+.95,-.9,.95,1.9,.6,0xe6d6b0,'ashlar')}}}if(B)g.add(B.mesh())}
export function rails(g,b,D){const G=b.ground,m=new Mesh3,c=[.42,.42,.43],own=(b.trains||[]).map(t=>t.track).filter(t=>t.own);if(!D.rail)return;
 const close=(x,z,r)=>b.route.some((q,i)=>i%4===0&&hypot(q[0]-x,q[2]-z)<r),taken=(x,z)=>own.some(t=>{const p=t.at(t.near(x,z));return hypot(p.x-x,p.z-z)<9});
 const rib=(a,b2,o)=>{const l=hypot(b2[0]-a[0],b2[1]-a[1])||1,nx=(b2[1]-a[1])/l,nz=-(b2[0]-a[0])/l,q=(p,s)=>[p[0]+nx*(o+s*.045),p[1]+nz*(o+s*.045)],V=p=>m.v(p[0],G.at(p[0],p[1])+.02,p[1],0,1,0,p[0],p[1],c);const A=q(a,-1),B=q(a,1),C=q(b2,1),E=q(b2,-1);V(A);V(B);V(C);V(A);V(C);V(E)};
 const pair=(a,e,mid=0)=>{rib(a,e,mid-.72);rib(a,e,mid+.72)};
 for(const l of D.rail.map(r=>line(r).slice(0,-1)))for(let i=0;i<l.length-1;i++){const n=max(1,round(hypot(l[i+1][0]-l[i][0],l[i+1][1]-l[i][1])/6)),at=t=>[lerp(l[i][0],l[i+1][0],t),lerp(l[i][1],l[i+1][1],t)];for(let j=0;j<n;j++){const a=at(j/n);if(close(...a,300)&&!taken(...a))pair(a,at((j+1)/n))}}
 for(const t of own)for(let s=0;s+6<=t.length;s+=6){const[a,e]=[t.at(s),t.at(s+6)];for(const mid of[0,-1.75])pair([a.x,a.z],[e.x,e.z],mid)}
 const q=m.mesh(M.rail);q.castShadow=false;g.add(q)}

// ---------- everything beyond: the hills, the rest of the city and its landmarks ----------
// the Knesset, the windmill and the campus tower have models of their own
const BY_HAND=[[-683,922,60],[1091,1473,16],[3202,-905,14]];
export function buildFar(b,D,Bins,lv){const g=new T.Group,G=b.ground,gl=D.guide,mx=gl.reduce((s,q)=>s+q[0],0)/gl.length,mz=gl.reduce((s,q)=>s+q[1],0)/gl.length,A=200,N=46,R=j=>330+(j/N)**2.1*11200,hy=[];
 // the far hills sink with the distance, so whatever stands on them takes its height from their own surface; close to the route the true ground is drawn
 const hill=(x,z)=>{const r=hypot(x-mx,z-mz),j=min(N-1,floor(N*(max(0,r-330)/11200)**(1/2.1))),b=cl((r-R(j))/(R(j+1)-R(j))),u=(atan2(z-mz,x-mx)/(2*PI)+1)%1*A,i=floor(u),H=j=>lerp(hy[j*(A+1)+i],hy[j*(A+1)+i+1],u-i);return lerp(H(j),H(j+1),b)};
 const way=(x,z)=>{let k=1e9;for(let j=0;j<gl.length-1;j++)k=min(k,segD(x,z,gl[j],gl[j+1]));return k},Y=(x,z)=>way(x,z)<332?G.raw(x,z):hill(x,z);
 {const p=[],c=[],ix=[];for(let j=0;j<=N;j++)for(let i=0;i<=A;i++){const a=i/A*2*PI,r=R(j),x=mx+cos(a)*r,z=mz+sin(a)*r,y=G.raw(x,z)-(j<3?5-j:0)-(r/113)**2*.05;hy.push(y);p.push(x,y,z);c.push(1,1,1)}for(let j=0;j<N;j++)for(let i=0;i<A;i++){const a=j*(A+1)+i,d=a+A+1;ix.push(a,a+1,d,d,a+1,d+1)}const q=new T.BufferGeometry;q.setAttribute('position',new T.Float32BufferAttribute(p,3));q.setAttribute('color',new T.Float32BufferAttribute(c,3));q.setIndex(ix);q.computeVertexNormals();g.add(new T.Mesh(q,M.hill))}
 const m=new Mesh3,r=new Mesh3,F=CITY.fb;for(let i=0;i<F.length;i+=6){const x=F[i],z=F[i+1],w=F[i+2],d=F[i+3],h=F[i+4],a=F[i+5]/100;const e=hypot(x-mx,z-mz);if(BY_HAND.some(([X,Z,R])=>hypot(x-X,z-Z)<R)||e>5200||e>2600&&w*d<420&&h<30)continue;if(way(x,z)<332)continue;const y=hill(x,z),C=cos(a),S=sin(a),P=[[-w/2,-d/2],[w/2,-d/2],[w/2,d/2],[-w/2,d/2]].map(([u,v])=>[x+u*C-v*S,z+u*S+v*C]),q=rng(i+5),t=STONES[floor(q()*6)].map(v=>v*(.72+.3*q())),sd=floor(q()*99),dn=max(4,...P.map(v=>y-hill(...v)+1));for(let j=0;j<4;j++)m.quad(P[(j+1)%4],P[j],y-dn,y-dn,y+h,y+h,t,[j%2?d:w,h,sd+j,0],-dn,h);const red=h<13&&q()<.33,rc=red?[.42,.17,.1]:ROOFS[floor(q()*6)].map(v=>v*.62);if(red){const o=[x,z],up=y+h+2.2;for(let j=0;j<4;j++){const A=P[j],B=P[(j+1)%4];const nx=(A[0]+B[0])/2-x,nz=(A[1]+B[1])/2-z,l=hypot(nx,nz)||1;for(const[v,yy]of[[A,y+h],[o,up],[B,y+h]])r.v(v[0],yy,v[1],nx/l*.4,.9,nz/l*.4,0,0,rc)}}else for(const j of[0,2,1,0,3,2])r.v(P[j][0],y+h,P[j][1],0,1,0,0,0,rc)}
 for(const[q,t]of[[m,facade()],[r,M.plain]])if(q.p.length){const e=q.mesh(t);e.castShadow=e.receiveShadow=false;e.frustumCulled=false;g.add(e)}
 const B=new Bins,at=CITY.at,Mt=(x,y,z,s=1,ry=0)=>new T.Matrix4().makeRotationY(ry).scale(new T.Vector3(s,s,s)).setPosition(x,y,z),cy=(x,z,r0,r1,h,y0,c,n='ashlar',seg=20)=>B.geo(new T.CylinderGeometry(r1,r0,h,seg),Mt(x,Y(x,z)+y0+h/2,z),c,n),dome=(x,z,r0,y0,c,n,sy=1)=>{const M=new T.Matrix4().makeScale(1,sy,1).setPosition(x,Y(x,z)+y0,z);B.geo(new T.SphereGeometry(r0,28,14,0,2*PI,0,PI/2),M,c,n)},bx=(x,z,w,h,d,y0,c,n='ashlar',ry=0)=>B.geo(new T.BoxGeometry(w,h,d),Mt(x,Y(x,z)+y0+h/2,z,1,ry),c,n);
 {const[x,z]=at.rock;bx(x,z,150,5,150,-1,0xd9ceb6);cy(x,z,26.8,26.8,5.5,4,0xeae4d6,'ashlar',8);cy(x,z,26.8,26.8,6.5,9.5,0x2f6f9a,'paint',8);cy(x,z,26.8,12,2,16,0x8b8f8c,'plain',8);cy(x,z,11.4,11.4,7,17,0x2f7fa0,'paint',28);dome(x,z,11.8,24,0xffc24a,'gold',1.12);cy(x,z,.25,.1,4,37,0xffc24a,'gold')}
 {const[x,z]=at.aqsa;bx(x,z-8,56,13,80,-1,0xded3ba,'ashlar',.1);cy(x,z+22,8.5,8.5,4,12,0xcfc8b8);dome(x,z+22,8.8,16,0x8d9396,'bronze',1.05)}
 if(lv!==2){const[x,z]=at.dormition;cy(x,z,13,13,20,0,0xe2d3ae,'ashlar',14);cy(x,z,14,.4,17,20,0x5f676b,'bronze',14);for(let i=0;i<4;i++){const a=PI/4+i*PI/2;cy(x+cos(a)*13,z+sin(a)*13,3,3,24,0,0xe2d3ae,'ashlar',8);cy(x+cos(a)*13,z+sin(a)*13,3.3,.2,7,24,0x5f676b,'bronze',8)}bx(x+8,z+34,8,38,8,0,0xe2d3ae);cy(x+8,z+34,4,4,3,38,0xd8c8a2,'ashlar',12);dome(x+8,z+34,4.3,41,0x5f676b,'bronze',1.2)}
 {const[x,z]=at.ascension;bx(x,z,7,40,7,0,0xeadfc6);bx(x,z,5,16,5,40,0xeadfc6);cy(x,z,3.2,.2,9,56,0x6e7f78,'bronze',8)}{const[x,z]=at.augusta;bx(x,z,60,18,34,0,0xe0d3b6);bx(x+24,z,11,46,11,0,0xe0d3b6);cy(x+24,z,7,.3,9,46,0x6e7f78,'bronze',4)}{const[x,z]=at.ymca;bx(x,z,30,16,26,0,0xe9d9b8);bx(x,z,10,40,10,0,0xe9d9b8);dome(x,z,5,40,0x9aa39e,'bronze')}
 const near=(x,z)=>way(x,z)<332?G.at(x,z):hill(x,z);hurva(B,near);towers(B,near);domes(B,near);knesset(B,near);scopus(B,near);g.add(windmill(B,near,Bins,M));bridge(B,Y);if(lv===2)tower(B,b);g.add(B.mesh(M,false));g.updateMatrixWorld(true);return g}
function hurva(bins,Y){const[x,z]=CITY.at.hurva,y=Y(x,z),low=new T.Matrix4().makeScale(1,.84,1).setPosition(0,y*.16,0),B={geo:(g,m,c,n)=>bins.geo(g,m.clone().premultiply(low),c,n)},W=0xf0e4ca,box=(cx,cy,cz,w,h,d,c=W,n='ashlar')=>B.geo(new T.BoxGeometry(w,h,d),new T.Matrix4().makeTranslation(x+cx,y+cy,z+cz),c,n);box(0,8,0,19,18,19);for(const i of[-1,1])for(const j of[-1,1]){box(i*8.6,9.5,j*8.6,3.4,21,3.4);B.geo(new T.SphereGeometry(1.8,14,8,0,2*PI,0,PI/2),new T.Matrix4().makeTranslation(x+i*8.6,y+20,z+j*8.6),0xf6f2e8,'plaster')}B.geo(new T.CylinderGeometry(7.4,7.4,4,32),new T.Matrix4().makeTranslation(x,y+18.6,z),W,'ashlar');for(let i=0;i<12;i++){const a=i*PI/6;B.geo(new T.BoxGeometry(.2,2.4,1.3),new T.Matrix4().makeRotationY(-a).setPosition(x+cos(a)*7.42,y+18.6,z+sin(a)*7.42),0x2a3036,'bronze')}B.geo(new T.CylinderGeometry(8.7,8.7,.4,32),new T.Matrix4().makeTranslation(x,y+17.2,z),W,'plaster');B.geo(new T.TorusGeometry(8.5,.09,6,40).rotateX(PI/2),new T.Matrix4().makeTranslation(x,y+18.6,z),0x3a3f42,'bronze');for(let i=0;i<40;i++)B.geo(new T.BoxGeometry(.06,1.2,.06),new T.Matrix4().makeTranslation(x+cos(i*PI/20)*8.5,y+18,z+sin(i*PI/20)*8.5),0x3a3f42,'bronze');B.geo(new T.SphereGeometry(7.6,32,14,0,2*PI,0,PI/2),new T.Matrix4().makeTranslation(x,y+20.6,z),0xf7f3ea,'plaster');B.geo(new T.CylinderGeometry(.9,1,1.6,12),new T.Matrix4().makeTranslation(x,y+28.7,z),W,'plaster');
 for(const[dx,dz,ry]of[[0,9.55,0],[0,-9.55,PI],[9.55,0,PI/2],[-9.55,0,-PI/2]]){const m=new T.Matrix4().makeRotationY(ry).setPosition(x+dx,y+8.6,z+dz);B.geo(new T.CircleGeometry(6,24,0,PI),m.clone().multiply(new T.Matrix4().makeTranslation(0,1.5,.02)),0xdccba6,'ashlar');B.geo(new T.PlaneGeometry(4.6,6.6),m.clone().multiply(new T.Matrix4().makeTranslation(0,-1,.05)),0x232a30,'bronze')}}
function tower(B,b){const[x0,z0]=CITY.at.minaret,x=1441,z=1003,y=b.ground.at(x,z),c=(r0,r1,h,yy,col,n='ashlar',s=22)=>B.geo(new T.CylinderGeometry(r1,r0,h,s),new T.Matrix4().makeTranslation(x,y+yy+h/2,z),col,n);c(3.4,3.2,14,0,0xe6d6b0,'ashlar',8);c(2,1.8,13,14,0xecdcb6);c(2.5,2.5,.5,26.6,0xf4e6c6);c(1.25,1.15,5.5,27,0xf0e2c0);c(1.6,1.6,.3,32.4,0xf4e6c6);c(1.35,.02,2.8,32.7,0x6e7f78,'bronze');}
// the bridge of strings at the entrance to the city, on its true curve
function bridge(B,Y){const l=line(CITY.bridge.sort((a,b)=>b.length-a.length)[0]).slice(0,-1),S=[0];for(let i=1;i<l.length;i++)S.push(S[i-1]+hypot(l[i][0]-l[i-1][0],l[i][1]-l[i-1][1]));const T_=S.at(-1),at=t=>{const s=t*T_;let i=1;while(i<S.length-1&&S[i]<s)i++;const k=(s-S[i-1])/(S[i]-S[i-1]||1);return[lerp(l[i-1][0],l[i][0],k),lerp(l[i-1][1],l[i][1],k)]},y0=max(Y(...at(0)),Y(...at(1)))+5,pt=t=>{const[x,z]=at(t);return new T.Vector3(x,y0+3*sin(t*PI),z)},tube=(a,q,r0,r1,n)=>{const d=new T.Vector3().subVectors(q,a),L=d.length();B.geo(new T.CylinderGeometry(r1,r0,L,n),new T.Matrix4().compose(a.clone().add(q).multiplyScalar(.5),new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),d.normalize()),new T.Vector3(1,1,1)),0xf4f5f2,'plain')};
 for(let i=0;i<40;i++){const a=pt(i/40),b=pt((i+1)/40),d=new T.Vector3().subVectors(b,a),yaw=atan2(d.x,d.z);B.geo(new T.BoxGeometry(11,2.2,d.length()+.4),new T.Matrix4().makeRotationY(yaw).setPosition((a.x+b.x)/2,(a.y+b.y)/2,(a.z+b.z)/2),0xf0f1ee,'plain')}
 const c=pt(.6),e=pt(.62),n=new T.Vector3(e.z-c.z,0,c.x-e.x).normalize(),base=c.clone().addScaledVector(n,7).setY(y0-6),mid=base.clone().addScaledVector(n,-7).setY(y0+58),top=mid.clone().addScaledVector(n,16).setY(y0+112);tube(base,mid,3.2,2.3,10);tube(mid,top,2.3,.8,10);for(let i=0;i<46;i++){const t=.06+i*.0195;if(t>.97)break;const k=abs(t-.6)/.55;tube(mid.clone().lerp(top,cl(1.05-k*.9)),pt(t),.14,.14,4)}}
// the closest real street to a place, for the signs
const EN={'אגריפס':'Agrippas St.','עץ חיים':'Etz Hayim St.','מחנה יהודה':'Mahane Yehuda St.','יפו':'Jaffa Rd.','התפוח':'HaTapuah St.','האפרסק':'HaAfarsek St.','השזיף':'HaShazif St.','השקד':'HaShaked St.','התות':'HaTut St.','האגוז':'HaEgoz St.','אהל משה':'Ohel Moshe St.','מזכרת משה':'Mazkeret Moshe St.','משכנות':'Mishkenot St.','האר"ז':'HaArizal St.','בוני החומה':'Bonei HaHoma','הפטריארכיה הארמנית':'Armenian Patriarchate Rd.','חב"ד':'Habad St.','היהודים':'HaYehudim St.','הקארדו':'The Cardo','גלעד':'Gilad St.','אררט':'Ararat St.','הר ציון':'Mount Zion','דוד':'David St.','השלשלת':'HaShalshelet St.','בית הבד':'Beit HaBad St.','ויה דולורוזה':'Via Dolorosa','הגיא':'HaGai St.','שוק הקצבים':'Butchers\' Market','פלא יועץ':'Pele Yoetz St.','המצודה':'HaMetsuda St.','טורא':'Tura St.','מלכי':'Malki St.','הבריכה':'HaBrekha St.','ימין משה':'Yemin Moshe St.','המגדל':'HaMigdal St.','התקוה':'HaTikva St.','HaTikva':'HaTikva St.','מוריסטן':'Muristan Rd.','סנט הלנה':'St. Helena St.','אור החיים':'Or HaHayim St.'};
export function streetAt(D,x,z,not){let b=null,bd=26;for(const[n,a]of D.names){if(!EN[n]||n===not)continue;for(let i=0;i<a.length-2;i+=2){const d=segD(x,z,[a[i]/10,a[i+1]/10],[a[i+2]/10,a[i+3]/10]);if(d<bd){bd=d;b=n}}}return b&&b+'|'+EN[b]}
