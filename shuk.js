// Jerusalem of today: the Mahane Yehuda market. Roofs of Agrippas Street, the clear roof over Etz Hayim Street,
// the open street, and the light rail over the bridge of strings. The paintings on the walls are the game's own.
import * as T from './three.js';
import * as K from './kit.js';
const {sin,cos,PI,abs,min,max,floor,sqrt,hypot,round}=Math;
const STONE=[0xf1e6cf,0xeadcc0,0xf4ead6,0xe6d8bc],PAINT=[0x3f7f8c,0x4f8a5b,0x8a9aa0,0xb8543c,0x3c5f96,0xd2a03c],STEEL=0x8f979c,DARK=0x252c33;
const Mt=(x=0,y=0,z=0,ry=0,rx=0,rz=0,s=1)=>new T.Matrix4().compose(new T.Vector3(x,y,z),new T.Quaternion().setFromEuler(new T.Euler(rx,ry,rz,'YXZ')),typeof s==='number'?new T.Vector3(s,s,s):new T.Vector3(...s));
const quad=(out,x,y,z,w,h,side,col,tex)=>{ // an upright rectangle on one of the four sides of a house: 0 front(+z) 1 back 2 right(+x) 3 left
 const a=side===0?[[x-w/2,y,z],[x+w/2,y,z],[x+w/2,y+h,z],[x-w/2,y+h,z]]:side===1?[[x+w/2,y,z],[x-w/2,y,z],[x-w/2,y+h,z],[x+w/2,y+h,z]]:side===2?[[x,y,z+w/2],[x,y,z-w/2],[x,y+h,z-w/2],[x,y+h,z+w/2]]:[[x,y,z-w/2],[x,y,z+w/2],[x,y+h,z+w/2],[x,y+h,z-w/2]];out.push([...a,col,tex,1,null])};
const box=(...a)=>K.collect(()=>K.box(...a));

// ---------- houses all around: stone blocks with rows of windows, water heaters, and the red tiles of Nahlaot ----------
const cache=new Map();
export function block(w,d,h,s,near,red=0){const key=[w,d,h,s,near,red].join();if(cache.has(key))return cache.get(key);const out=[];let q=s*7919|0;const R=()=>((q=Math.imul(1664525,q)+1013904223|0)>>>0)/4294967296;
 const st=STONE[floor(R()*4)],fl=max(1,floor(h/3.1)),fh=h/fl,sh=PAINT[floor(R()*5)];out.push(...box(0,0,0,w,h,d,st,2),...box(0,h,0,w+.3,.22,d+.3,0xf3ead8,4));
 for(let f=0;f<fl;f++){const y=f*fh+fh*.32;if(near&&f)out.push(...box(0,f*fh-.08,0,w+.1,.14,d+.1,0xe9dcc2,4));
  for(let side=0;side<4;side++){const L=side<2?w:d,o=(side<2?d:w)/2+.03,n=max(2,round(L/2.9));for(let i=0;i<n;i++){if(R()<.12)continue;const u=(i+.5-n/2)*L/n,x=side===2?o:side===3?-o:u,z=side===0?o:side===1?-o:u,lit=R()<.3,ww=.95+.25*R(),sg=side===0||side===2?1:-1;
    quad(out,x,y,z,ww,1.35,side,lit?0xffd9a0:DARK,lit?16:29);if(!near)continue;
    const e=.03*sg;if(R()<.7)for(const k of R()<.5?[-1,1]:[1]){const du=k*(ww/2+.2);quad(out,side<2?x+du:x+e,y,side<2?z+e:z+du,.4,1.35,side,sh,0)}
    quad(out,side<2?x:x+e*2,y-.12,side<2?z+e*2:z,ww+.3,.12,side,0xf6eedd,4);
    if(R()<.16){const D=.38,X=side<2?x+.2:x+sg*D/2,Z=side<2?z+sg*D/2:z+.2;out.push(...box(X,y-.85,Z,side<2?.8:D,.6,side<2?D:.8,0xdfe0dc,0))}
    if(f&&R()<.13){const D=1.1,X=side<2?x:x+sg*D/2,Z=side<2?z+sg*D/2:z,W=side<2?2.4:D,E=side<2?D:2.4;out.push(...box(X,f*fh,Z,W,.14,E,0xe9dcc2,4),...box(X,f*fh+.95,Z,W,.06,E,0x5a6268,0));for(let j=-3;j<=3;j++)quad(out,X+(side<2?j*W/6.6:sg*D*.47),f*fh+.14,Z+(side<2?sg*D*.47:j*E/6.6),.05,.82,side,0x5a6268,0)}}}}
 if(red&&h<15){const a=w/2+.45,b=d/2+.45,H=1.9,r=max(0,b-a)*.9,c=0xb4583c,y=h+.22,k=1.3,q=(x,Y,z,u,v)=>[x,Y,z,1,u/k,v/k],sa=hypot(a,H),sb=hypot(b-r,H),Z=0xffffff;out.push([q(-a,y,b,-a,0),q(a,y,b,a,0),q(0,y+H,r,0,sb),null,Z,106,1,null],[q(a,y,-b,-a,0),q(-a,y,-b,a,0),q(0,y+H,-r,0,sb),null,Z,106,1,null],[q(a,y,b,-b,0),q(a,y,-b,b,0),q(0,y+H,-r,r,sa),q(0,y+H,r,-r,sa),Z,106,1,null],[q(-a,y,-b,-b,0),q(-a,y,b,b,0),q(0,y+H,r,r,sa),q(0,y+H,-r,-r,sa),Z,106,1,null]);out.push(...box(0,y-.1,0,2*a,.1,2*b,0xe9dcc2,4))}
 else{for(const k of[-1,1]){out.push(...box(k*(w/2-.02),h+.2,0,.2,.6,d+.2,0xf1e7d2,4),...box(0,h+.2,k*(d/2-.02),w+.2,.6,.2,0xf1e7d2,4))}const n=near?3:2;for(let i=0;i<n;i++){const x=(i-(n-1)/2)*w/(n+.4),z=(R()-.5)*d*.5;out.push(...box(x,h+1.25,z,1.25,.52,.52,0xf6f6f2,0),...box(x,h+.2,z,.08,1.1,.08,0x6a7074,0),[[x-.55,h+.3,z+1.6],[x+.55,h+.3,z+1.6],[x+.55,h+1.3,z+.3],[x-.55,h+1.3,z+.3],0x1d2c44,29,1,null])}
  if(R()<.6)out.push(...box(w*.22,h,-d*.2,2.6,2.3,2.8,st,2))}
 cache.set(key,out);return out}

// ---------- things that stand on roofs ----------
export function boiler(B,x,y,z,a){const g=(three,m,c,n)=>B.geo(three,Mt(x,y,z,a).multiply(m),c,n),cyl=(r,l,m,c,n='plain')=>g(new T.CylinderGeometry(r,r,l,18),m,c,n);
 cyl(.3,1.3,Mt(0,1.42,-.45,0,0,PI/2),0xf7f7f3);for(const s of[-1,1]){cyl(.305,.05,Mt(s*.45,1.42,-.45,0,0,PI/2),0xb9bfc2);cyl(.022,1.15,Mt(s*.5,.56,-.62),STEEL,'bronze');cyl(.022,1.15,Mt(s*.5,.56,-.28),STEEL,'bronze');cyl(.02,1.75,Mt(s*.56,.72,.36,0,PI/2-.62),STEEL,'bronze')}
 g(new T.BoxGeometry(1.2,.08,1.8),Mt(0,.76,.38,0,.62),0xb8bec2,'bronze');g(new T.BoxGeometry(1.1,.02,1.7),Mt(0,.803,.4,0,.62),0x16263e,'bronze');for(let i=-3;i<=3;i++)g(new T.BoxGeometry(.012,.012,1.68),Mt(i*.15,.816,.408,0,.62),0x4a5f7e,'bronze');cyl(.018,1.1,Mt(.42,1.05,.02,0,.62-PI/2),0xb87340,'bronze')}
export function acUnit(B,x,y,z,a){B.geo(new T.BoxGeometry(.95,.68,.36),Mt(x,y+.42,z,a),0xeceeea,'plain');B.geo(new T.CylinderGeometry(.27,.27,.02,24),Mt(x,y+.42,z,a).multiply(Mt(-.14,0,.185,0,PI/2)),0x3a4146,'plain');for(let i=0;i<4;i++)B.geo(new T.TorusGeometry(.06+i*.062,.008,5,22),Mt(x,y+.42,z,a).multiply(Mt(-.14,0,.2)),0xc9cdca,'plain');for(const s of[-1,1])B.geo(new T.BoxGeometry(.08,.09,.4),Mt(x,y+.045,z,a).multiply(Mt(s*.32,0,0)),0x6a6e70,'plain')}
export function dish(B,x,y,z,a){const m=Mt(x,y,z,a);B.geo(new T.CylinderGeometry(.03,.035,1.05,8),m.clone().multiply(Mt(0,.52,0)),STEEL,'bronze');B.geo(new T.SphereGeometry(.62,20,8,0,2*PI,0,.72),m.clone().multiply(Mt(0,1.1,-.42,0,PI/2-.5)),0xe9ebe8,'plain');B.geo(new T.CylinderGeometry(.012,.012,.62,6),m.clone().multiply(Mt(0,1.12,.3,0,1.2)),STEEL,'bronze');B.geo(new T.BoxGeometry(.09,.09,.14),m.clone().multiply(Mt(0,1.22,.58)),0x3a3f42,'plain')}
export function antenna(B,x,y,z,a){const m=Mt(x,y,z,a);B.geo(new T.CylinderGeometry(.018,.022,2.6,6),m.clone().multiply(Mt(0,1.3,0)),STEEL,'bronze');for(let i=0;i<7;i++)B.geo(new T.CylinderGeometry(.008,.008,.95-i*.09,5),m.clone().multiply(Mt(0,2.45,-.55+i*.18,0,0,PI/2)),STEEL,'bronze');B.geo(new T.CylinderGeometry(.01,.01,1.2,5),m.clone().multiply(Mt(0,2.45,0,0,PI/2)),STEEL,'bronze')}
export function lantern(B,x,y,z){const g=(q,m,c,n)=>B.geo(q,Mt(x,y,z).multiply(m),c,n);g(new T.CylinderGeometry(.13,.17,.14,16),Mt(0,.07,0),0x2c3336,'bronze');g(new T.CylinderGeometry(.032,.042,1.75,10),Mt(0,.95,0),0x2c3336,'bronze');g(new T.LatheGeometry([[.3,1.62],[.285,1.66],[.17,1.78],[.06,1.84],[.05,1.92],[0,1.94]].map(p=>new T.Vector2(...p)),24),Mt(),0x2f7f78,'plain');g(new T.LatheGeometry([[.285,1.625],[.17,1.75],[.05,1.8],[0,1.8]].map(p=>new T.Vector2(...p)),24),Mt(),0xfff2d8,'plain');g(new T.SphereGeometry(.085,14,10),Mt(0,1.6,0),0xfff0c8,'win')}

// a roof of today, and the house under it
export function building(b,p,w,len,y,o){const B=b.bin(),R=b.r,st=STONE[floor(R()*4)],G=b.gy-y-1,add=f=>B.add(f,p.x,y,p.z,p.yaw),white=R()<.6;
 add(K.collect(()=>{K.box(0,G,0,w,-G-.3,len,st,2);K.box(0,-.3,0,w+.24,.3,len+.24,0xf1e8d6,4);K.box(0,0,0,w-.1,.012,len-.1,white?0xf2f1ec:0xcfcdc8,4);
  for(let i=1;i<len/3.4-.4;i++){const z=-len/2+i*3.4;K.KIT.out.push([[-w/2+.2,.016,z+.02],[w/2-.2,.016,z+.02],[w/2-.2,.016,z-.02],[-w/2+.2,.016,z-.02],white?0xd6d2c6:0xb4b1aa,4,1,null])}
  for(const s of[-1,1])K.box(s*(w/2+.02),0,0,.18,.26,len+.1,0xeee3cc,4)}));
 const out=[],n=max(2,round(w/2.8)),sh=PAINT[floor(R()*5)];for(let f=0;f<3;f++){const Y=-2.5-f*3.1;if(Y<G)break;for(let i=0;i<n;i++){const X=(i+.5-n/2)*w/n;if(o.pic&&f===0||o.climb&&abs(X)<2.4)continue;
   out.push(...box(X,Y-.06,len/2+.05,1.3,1.62,.1,0xf6eedd,4));quad(out,X,Y+.05,len/2+.11,1.02,1.4,0,R()<.35?0xffd9a0:DARK,16);out.at(-1)[5]=out.at(-1)[4]===DARK?29:16;for(const k of[-1,1]){out.push(...box(X+k*.82,Y,len/2+.09,.5,1.48,.05,sh,0));for(let j=0;j<8;j++)quad(out,X+k*.82,Y+.1+j*.17,len/2+.12,.42,.03,0,0x26343a,0)}
   if(R()<.3)acUnit(B,...b.at(X+.3,len/2+.32,p),0,0)}}
 add(out.filter(Boolean));
 for(let s=-1;s<=1;s+=2){const f=[];for(let k=0;k<3;k++)for(let i=0;i<len/3-.6;i++)quad(f,s*(w/2+.03),-2.7-k*3.1,(i+.7-len/6)*3,1,1.35,s>0?2:3,R()<.3?0xffd9a0:DARK,16),f.at(-1)[5]=f.at(-1)[4]===DARK?29:16;add(f)}
 if(o.bare)return;
 // what stands on it stays at the sides, away from the way through
 const busy=o.kit||0,lampS=o.lamp||0;let s=busy?-busy:lampS?-lampS:(R()<.5?1:-1);const spot=(lx,lz)=>b.at(lx,lz,p),solid=(lx,lz,hx,hz,h)=>{const[x,z]=spot(lx,lz);b.plat({kind:'crate',x,z,y:y+h,hx,hz,b:y})};
 if(w>5&&len>8.5&&!o.stall&&!o.tree){const n2=R()<.55?2:1;for(let i=0;i<n2;i++){const lx=s*(w/2-.95),lz=-len*.12+(i-(n2-1)/2)*2.5,[x,z]=spot(lx,lz);boiler(B,x,y,z,p.yaw+(s>0?-PI/2:PI/2)*.0);solid(lx,lz-.1,.62,.85,1.45)}}
 if(R()<.7){const lx=-s*(w/2-.55),lz=len/2-1.2,[x,z]=spot(lx,lz);acUnit(B,x,y,z,p.yaw+s*PI/2);solid(lx,lz,.24,.5,.78)}
 if(R()<.75){const[x,z]=spot(s*(w/2-.4),-len/2+.7);dish(B,x,y,z,p.yaw+PI+.5*s)}if(R()<.55){const[x,z]=spot(-s*(w/2-.3),-len/2+.5);antenna(B,x,y,z,R()*3)}}

// ---------- the clear roof over Etz Hayim Street, with the closed market under it on a Friday evening ----------
const FR=new T.SphereGeometry(.1,6,4);
const FRUIT=[0xf08a24,0xf2cf3a,0xc9342c,0x84ad3c,0x57294f,0xdb4a2d,0xe8a23a,0x9db84a];
export function hall(b,p,w,len,y,o){const B=b.bin(),R=b.r,H=6.2,W=w+2.2,G=b.gy-y-1,add=f=>B.add(f,p.x,y,p.z,p.yaw),at=(x,Y,z,m=Mt())=>{const[a,c]=b.at(x,z,p);return Mt(a,y+Y,c,p.yaw).multiply(m)};
 add(K.collect(()=>{
  K.box(0,G,0,W+4,-G-H,len,0xd8cdb8,2);K.box(0,-H,0,3.4,.02,len,0xcfc6b6,4);for(let i=0;i<len/1.1;i++)K.box(0,-H+.02,-len/2+(i+.5)*1.1,3.4,.004,.04,0xa89f90,0);
  for(const s of[-1,1]){K.box(s*(W/2+1),-H,0,2,H-.75,len,STONE[floor(R()*4)],2);K.box(s*(W/2+1),-.75,0,2.2,.16,len,0xf0e6d2,4);K.box(s*(W/2-.05),-.62,0,.16,.2,len,0x7b858a,29)}
  // closed shutters, each in its own colour, and a sign board over every shop
  const n=round(len/3);for(const s of[-1,1])for(let i=0;i<n;i++){const z=(i+.5-n/2)*len/n,c=PAINT[floor(R()*6)],x=s*(W/2-.03);K.box(x,-H,z,.08,2.7,len/n-.5,c,0);for(let j=0;j<12;j++)quad(K.KIT.out,x-s*.046,-H+.12+j*.215,z,len/n-.54,.03,s>0?3:2,0x39464c,0);K.box(x-s*.06,-H+2.85,z,.12,.55,len/n-.3,[0xf3e9d2,0x2f5f7a,0xa8382f,0x3d6b46][floor(R()*4)],0)}
  // the steel: beams across, light rails along, a walk in the middle
  const m=round(len/2.4);for(let i=0;i<=m;i++){const z=-len/2+i*len/m;K.box(0,-.34,z,W,.2,.1,0x7b858a,29);K.box(0,-1.15,z,W,.05,.05,0x7b858a,29);for(let k=-3;k<=3;k++)K.beam([k*W/7,-1.12,z],[(k+(k<0?.5:-.5))*W/7,-.3,z],.02,0x7b858a,29,5)}
  for(const x of[-W/2+.1,-w*.28,w*.28,W/2-.1])K.box(x,-.12,0,.07,.08,len,0xa9b2b6,29);
  K.box(0,-.03,0,1.1,.03,len,0xa3abaf,29);for(let i=0;i<len/.32;i++){const z=-len/2+(i+.5)*.32;K.KIT.out.push([[-.54,.006,z+.025],[.54,.006,z+.025],[.54,.006,z-.025],[-.54,.006,z-.025],0x6d767b,29,1,null])}for(const s of[-1,1])K.box(s*.56,-.02,0,.04,.05,len,0xc4cbce,29);
  for(const e of[-1,1])K.box(0,-.5,e*(len/2-.04),W+.1,.5,.09,0x6f8f96,29)}));
 // panes: clear, ribbed sheets, one beside the other
 const gl=[],n=round(len/1.2);for(let i=0;i<n;i++)for(const s of[-1,1]){const z0=-len/2+i*len/n+.03,z1=z0+len/n-.06,x0=s*.58,x1=s*(W/2),Y=-.015,V=-.1,c=[0xd8f0f2,0xe4f4ee,0xcfe8ef][(i*7+(s>0?3:0))%3];gl.push(s>0?[[x0,Y,z1],[x1,V,z1],[x1,V,z0],[x0,Y,z0],c,105,1,null]:[[x1,V,z1],[x0,Y,z1],[x0,Y,z0],[x1,V,z0],c,105,1,null])}add(gl);
 // stalls with what is left of the day: slanted boards of fruit, sacks of spice in cones, bulbs on wires
 const st=round(len/2.1);for(const s of[-1,1])for(let i=0;i<st;i++){const z=(i+.5-st/2)*len/st,x=s*(W/2-1.25);if(R()<.12)continue;add(K.collect(()=>{K.box(x,-H,z,1.35,.62,len/st-.2,0x6f4a2e,5);K.box(x+s*.3,-H+.62,z,.8,.22,len/st-.2,0x8a6040,5)}));
  if(R()<.22)for(let k=0;k<3;k++){const c=[0xb5341f,0xd99a1f,0x8a5a24,0x6f7a2c,0xe2c062][floor(R()*5)];B.geo(new T.CylinderGeometry(.26,.22,.3,12),at(x-s*.1,-H+.78,z+(k-1)*.62),0xcdb48a,'linen');B.geo(new T.ConeGeometry(.25,.34,14),at(x-s*.1,-H+1.08,z+(k-1)*.62),c,'clay')}
  else for(let k=0;k<2;k++){const c=FRUIT[floor(R()*8)],zz=z+(k-.5)*.92;add(K.collect(()=>{K.box(x-s*.15,-H+.66,zz,1,.1,.84,0xb98a56,5)}));for(let a=0;a<5;a++)for(let e=0;e<4;e++){const X=x-s*.15+(a-2)*.19+R()*.03,Z=zz+(e-1.5)*.19+R()*.03,up=.8+(s*(X-x)+.5)*.18+(a>0&&a<4&&e>0&&e<3&&R()<.7?.13:0);B.geo(FR,at(X,-H+up,Z),c,'fruit2')}}}
 const nb=round(len/2.4);for(let i=0;i<nb;i++){const z=(i+.5-nb/2)*len/nb;for(const s of[-1,1]){B.geo(new T.CylinderGeometry(.008,.008,1.3,4),at(s*1.5,-1.8,z),0x2a2f33,'plain');B.geo(new T.LatheGeometry([[.24,0],[.2,.07],[.06,.16],[0,.17]].map(q=>new T.Vector2(...q)),16),at(s*1.5,-2.5,z),0x2f7f78,'plain');B.geo(new T.SphereGeometry(.08,10,8),at(s*1.5,-2.5,z),0xffe2a8,'win')}}
 b.fx.push({t:'hall',x:p.x,y:y-3.6,z:p.z,len,yaw:p.yaw})}

// ---------- the open street under the basket: two rows of shops with striped awnings ----------
export function street(b,len,drop){const B=b.bin(),R=b.r,c={x:b.x,z:b.z,yaw:b.yaw},y=b.y-drop-6.4,G=b.gy-y-1,add=(f,lx,Y,lz)=>{const[x,z]=b.at(lx,lz,c);B.add(f,x,y+Y,z,b.yaw)};
 add(K.collect(()=>{K.box(0,G,0,15,-G,len-.3,0xcfc6b6,4);for(let i=0;i<len/1.4;i++)K.box(0,0,-len/2+(i+.5)*1.4,7,.004,.05,0xa89f90,0)}),0,0,-len/2);
 const n=round((len-2)/3.2),w=(len-1)/n;for(const s of[-1,1])for(let i=0;i<n;i++){const z=-.5-(i+.5)*w,col=[0xb8322e,0x2f7a4a,0x2d5f94,0xd8902c][floor(R()*4)],h=3.5+floor(R()*2)*.35;
  add(K.collect(()=>{K.box(s*5.6,0,0,3,h,w-.04,STONE[floor(R()*4)],2);K.box(s*5.6,h,0,3.2,.2,w,0xf1e8d6,4);K.box(s*4.08,0,0,.06,2.5,w-.6,PAINT[floor(R()*6)],0);for(let j=0;j<11;j++)quad(K.KIT.out,s*4.044,.1+j*.22,0,w-.64,.03,s>0?3:2,0x39464c,0);
   K.box(s*3.35,0,0,1.2,.75,w-.5,0x7a5232,5);for(let k=0;k<8;k++){const a=(k-4)*(w-.2)/8,e=a+(w-.2)/8,x0=s*4.1,x1=s*2.35,q=[[x0,3,a],[x0,3,e],[x1,2.35,e],[x1,2.35,a]];K.KIT.out.push([...(s>0?q:q.reverse()),k%2?0xf6efe0:col,6,1,null]);const v=[[x1,2.35,a],[x1,2.35,e],[x1,2.1,e],[x1,2.1,a]];K.KIT.out.push([...(s>0?v:v.reverse()),k%2?0xf6efe0:col,6,1,null])}}),0,0,z);
  for(let k=0;k<3;k++){const f=FRUIT[floor(R()*8)];for(let a=0;a<4;a++)for(let e=0;e<4;e++){const[x,zz]=b.at(s*3.3+(a-1.5)*.2,z+(k-1)*.86+(e-1.5)*.19,c);B.geo(FR,Mt(x,y+.85+(a%3&&e%3?.12:0),zz),f,'fruit2')}}}}

// ---------- light rail ----------
const loft=(secs,prof,closed=true)=>{const p=[],ix=[],n=prof.length;for(const[z,sx,sy]of secs)for(const[x,y]of prof)p.push(x*sx,.35+(y-.35)*sy,z);for(let i=0;i<secs.length-1;i++)for(let j=0;j<n-(closed?0:1);j++){const a=i*n+j,b=i*n+(j+1)%n;ix.push(a,b,a+n,b,b+n,a+n)}const g=new T.BufferGeometry;g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.setIndex(ix);g.computeVertexNormals();return g};
export function tramMesh(Bins,H,L){const b=new Bins,h=L/2,prof=[],r=.42,w=1.38,top=H;for(const[cx,cy,a0]of[[w-r,top-r,0],[-w+r,top-r,PI/2],[-w+.18,.53,PI],[w-.18,.53,PI*1.5]])for(let i=0;i<=6;i++){const a=a0+i*PI/12,q=cy>1?r:.18;prof.push([cx+cos(a)*q,cy+sin(a)*q])}
 const nose=[[0,.66,.72],[.16,.8,.84],[.45,.92,.94],[.95,.985,.99],[1.7,1,1]],half=s=>nose.map(([z,a,c])=>[s*(h-z),a,c]).concat([[s*.42,1,1]]),I=Mt();
 for(const s of[-1,1]){let sec=half(s);if(s>0)sec=sec.reverse();b.geo(loft(sec,prof),I,0xe4e8ea,'paint');
  for(const k of[-1,1]){const strip=(y0,y1,off,c,n)=>{const q=[[k*(w+off),y0],[k*(w+off),(y0+y1)/2],[k*(w+off),y1]];b.geo(loft(sec.filter(([z])=>abs(z)<h-.4),k>0?q:q.reverse(),false),I,c,n)};strip(1.42,2.6,.012,0x1b242c,'bronze');strip(.72,.9,.012,0x3f8fc4,'paint');
   for(const z of[-.2,.22,.62])for(const e of[-.62,0,.62])b.geo(new T.BoxGeometry(.02,2.15,.03),Mt(k*(w+.02),1.7,s*h*(.5+z*.7)+e),0x4a545c,'plain')}
  // the driver's window and two lights
  const z=s*h,g=new T.SphereGeometry(1,20,12,0,PI*2,0,PI/2);b.geo(g,Mt(0,1.98,z-s*.12,0,s*PI/2,0,[.8,.26,.66]),0x141c23,'bronze');for(const k of[-1,1])b.geo(new T.SphereGeometry(.1,12,8),Mt(k*.62,.95,z-s*.03),0xfff4dc,'win')}
 b.geo(loft([[.43,.95,.97],[.26,.9,.95],[.13,.95,.97],[0,.9,.95],[-.13,.95,.97],[-.26,.9,.95],[-.43,.95,.97]],prof),I,0x2b3238,'plain');
 for(const s of[-1,1])for(const z of[.28,.62]){b.geo(new T.BoxGeometry(1.5,.02,1.7),Mt(0,H+.004,s*h*z),0xb9c0c4,'bronze');for(let i=0;i<8;i++)b.geo(new T.BoxGeometry(1.4,.012,.05),Mt(0,H+.018,s*h*z-.7+i*.2),0x6d767b,'bronze')}
 for(const s of[-1,1])for(const z of[.25,.72])b.geo(new T.BoxGeometry(2.1,.42,1.9),Mt(0,.3,s*h*z),0x2b3238,'plain');return b.mesh()}

// the bridge: a white deck, rails, a leaning mast and its strings
export function bridge(b,len,y){const B=b.bin(),c={x:b.x,z:b.z,yaw:b.yaw},at=(x,Y,z)=>{const[a,d]=b.at(x,z,c);return new T.Vector3(a,y+Y,d)},add=(f,z)=>{const[x,zz]=b.at(0,z,c);B.add(f,x,y,zz,b.yaw)},WH=0xf4f5f2;
 add(K.collect(()=>{K.box(0,-.3,0,8.4,.3,len,0xd9d7d0,4);K.box(0,-1.5,0,5.2,1.2,len,WH,0);for(const s of[-1,1]){K.box(s*4.15,-.55,0,.22,.85,len,WH,0);K.box(s*4.15,1.05,0,.09,.07,len,0xc4cbce,29);for(let i=0;i<len/2;i++){K.box(s*4.15,.3,-len/2+i*2+1,.06,.76,.08,0xaab2b6,29)}K.box(s*.72,0,0,.07,.05,len,0x5d5a56,29);K.box(s*.72,.0,0,.2,.012,len,0x8d8a84,0)}
  for(let i=0;i<len/1.3;i++)for(const s of[-1,1])K.box(s*2.8,0,-len/2+(i+.5)*1.3,2.3,.006,.05,0xb9b6ae,0);const G=b.gy-y;for(const z of[-.3,.3])K.box(0,G,z*len,2.6,-G-1.5,1.6,WH,0)}),-len/2);
 const V=(x,Y,z)=>at(x,Y,-len*.5+z),P=[V(-6.4,-14,2),V(-6.8,9,3.5),V(-5.6,21,1),V(-4.6,33,-5)],tube=(a,q,r0,r1,n,col,gr='plain')=>{const d=new T.Vector3().subVectors(q,a),l=d.length(),m=new T.Matrix4().compose(a.clone().add(q).multiplyScalar(.5),new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),d.normalize()),new T.Vector3(1,1,1));B.geo(new T.CylinderGeometry(r1,r0,l,n),m,col,gr)};
 for(let i=0;i<3;i++)tube(P[i],P[i+1],[.95,.85,.62][i],[.85,.62,.3][i],i?10:12,WH);for(const q of P.slice(1,3))B.geo(new T.SphereGeometry(q===P[1]?.86:.63,14,10),new T.Matrix4().setPosition(q),WH,'plain');
 const N=30;for(let i=0;i<N;i++)for(const s of[-1,1]){const t=(i+1)/N,h=1-t*.9,a=h>.5?P[2].clone().lerp(P[3],(h-.5)*2):P[1].clone().lerp(P[2],h*2),q=at(-4.15,.25,-len*.5+s*(3+t*(len*.5-4)));tube(a,q,.032,.032,5,WH)}}

// ---------- pictures: street signs and paintings of the game's own cats ----------
const pics=new Map();
export function picture(kind){if(pics.has(kind))return pics.get(kind);const sign=kind.startsWith('sign:'),c=document.createElement('canvas');c.width=sign?512:1024;c.height=sign?200:640;const g=c.getContext('2d'),t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=8;
 const draw=()=>{const w=c.width,h=c.height;if(sign){const[he,en]=kind.slice(5).split('|');g.fillStyle='#f4f2ea';g.fillRect(0,0,w,h);g.fillStyle='#1f5fa8';g.beginPath();g.roundRect(10,10,w-20,h-20,18);g.fill();g.fillStyle='#fff';g.textAlign='center';g.direction='rtl';g.font='700 82px Fredoka';g.fillText(he,w/2,98);g.direction='ltr';g.font='600 42px Fredoka';g.fillText(en,w/2,160)}
  else{const day=kind==='cat';g.fillStyle=day?'#1f7f86':'#f0a83a';g.fillRect(0,0,w,h);const sun=g.createRadialGradient(w/2,h*.55,60,w/2,h*.55,520);sun.addColorStop(0,day?'#ffd257':'#fff0b8');sun.addColorStop(.42,day?'#f79a3a':'#f7c04c');sun.addColorStop(.43,day?'#1f7f86':'#e88a2e');sun.addColorStop(1,day?'#15555f':'#d2622a');g.fillStyle=sun;g.fillRect(0,0,w,h);
   for(let i=0;i<22;i++){const a=i/22*6.283;g.save();g.translate(w/2,h*.55);g.rotate(a);g.fillStyle=i%2?'#ffffff1f':'#0000000f';g.beginPath();g.moveTo(230,-14);g.lineTo(760,-52);g.lineTo(760,52);g.lineTo(230,14);g.fill();g.restore()}
   const E=(x,y,a,b,f,r=0)=>{g.fillStyle=f;g.beginPath();g.ellipse(x,y,a,b,r,0,7);g.fill()};
   if(day){g.save();g.translate(w/2,h*.56);for(const s of[-1,1]){g.save();g.scale(s,1);g.fillStyle='#d9661f';g.beginPath();g.moveTo(60,-130);g.lineTo(186,-262);g.quadraticCurveTo(214,-120,190,-40);g.fill();g.fillStyle='#f7b49a';g.beginPath();g.moveTo(104,-140);g.lineTo(172,-216);g.quadraticCurveTo(186,-130,168,-86);g.fill();g.restore()}E(0,0,206,176,'#ee7f2b');E(0,88,120,84,'#fff1dc');for(const s of[-1,1]){E(s*82,-14,50,54,'#fff');E(s*82,-10,40,46,'#7fb04a');E(s*82,-8,20,38,'#20140f');E(s*82-10,-26,10,12,'#fff');g.strokeStyle='#fff';g.lineWidth=6;for(let i=-1;i<2;i++){g.beginPath();g.moveTo(s*96,64+i*16);g.lineTo(s*262,44+i*42);g.stroke()}}
    for(let i=-1;i<2;i++){g.fillStyle='#b8501a';g.beginPath();g.moveTo(i*46-14,-172+abs(i)*12);g.lineTo(i*46+14,-172+abs(i)*12);g.lineTo(i*34,-92);g.fill()}g.fillStyle='#d2486a';g.beginPath();g.moveTo(-20,42);g.lineTo(20,42);g.lineTo(0,64);g.fill();g.strokeStyle='#5a2a1a';g.lineWidth=7;g.beginPath();g.moveTo(-34,88);g.quadraticCurveTo(-14,104,0,64);g.quadraticCurveTo(14,104,34,88);g.stroke();g.fillStyle='#c5222f';g.beginPath();g.moveTo(-176,136);g.quadraticCurveTo(0,238,176,136);g.lineTo(190,190);g.quadraticCurveTo(0,300,-190,190);g.fill();g.restore()}
   for(const[x,y,r]of day?[[150,500,86],[880,508,92],[110,170,54],[930,150,60]]:[[512,360,170],[210,430,110],[820,430,116],[330,150,70],[720,150,74]]){E(x,y,r,r,'#c01f35');E(x-r*.3,y-r*.32,r*.32,r*.22,'#ff7f86',-.6);g.fillStyle='#8f1526';g.beginPath();for(let i=0;i<5;i++){g.lineTo(x-r*.34+i*r*.17,y-r*(i%2?.9:1.3))}g.lineTo(x+r*.2,y-r*.8);g.lineTo(x-r*.2,y-r*.8);g.fill()}
   g.fillStyle='#0000001c';for(let y=0;y<h;y+=32){g.fillRect(0,y,w,7);g.fillStyle='#ffffff18';g.fillRect(0,y+7,w,3);g.fillStyle='#0000001c'}}
  t.needsUpdate=true};draw();document.fonts?.load('700 40px Fredoka','אa').then(draw).catch(()=>{});pics.set(kind,t);return t}

// ---------- Nahlaot: a slope of red tiles to slide down, with a house under it ----------
export function tiles(b,p,len,drop){const B=b.bin(),w=p.hx*2+.5,L=len+.3,sl=drop/len,an=Math.atan(sl),R=b.r,put=(x,z,dy,m)=>{const[a,c]=b.at(x,z,p);return Mt(a,p.y+sl*z+dy,c,p.yaw,-an).multiply(m)};
 const n=round(w/.34),rows=round(L/.46),half=new T.CylinderGeometry(.13,.155,.52,7,1,true,-PI/2,PI);half.rotateX(-PI/2);
 for(let i=0;i<n;i++)for(let j=0;j<rows;j++){const x=(i+.5-n/2)*w/n,z=(j+.5-rows/2)*L/rows,c=[0xc0603f,0xb5543a,0xc86c48,0xa94c34,0xbd5a3a][floor(R()*5)];B.geo(half,put(x,z,-.12,Mt()),c,'clay')}
 const y0=p.y+sl*L/2-.12,y1=p.y-sl*L/2-.12,G=b.gy-1,st=STONE[floor(R()*4)],P=(x,y,z)=>{const[a,c]=b.at(x,z,p);return[a,y,c]},W=w/2-.25,D=len/2-.3,f=[];
 B.geo(new T.BoxGeometry(w,.06,L/cos(an)),put(0,0,-.17,Mt()),0x9a4630,'clay');
 for(const s of[-1,1]){const q=[P(s*W,G,D),P(s*W,G,-D),P(s*W,y1-.05,-D),P(s*W,y0-.05,D)];f.push([...(s>0?q:q.reverse()),st,2,1,null])}
 f.push([P(-W,G,D),P(W,G,D),P(W,y0-.05,D),P(-W,y0-.05,D),st,2,1,null],[P(W,G,-D),P(-W,G,-D),P(-W,y1-.05,-D),P(W,y1-.05,-D),st,2,1,null]);B.add(f);
 // a chimney at one side, and a skylight
 const[a,c]=b.at(w/2-.55,len*.12,p);B.add(box(0,-.6,0,.55,1.7,.55,0xf1e8d6,4),a,p.y+sl*len*.12,c,p.yaw);B.add(box(0,1.1,0,.7,.12,.7,0xb5543a,26),a,p.y+sl*len*.12,c,p.yaw)}
// bougainvillea, spilling over the edge of a roof
export function bloom(b,p,y,s,z,n=230){const B=b.bin(),R=b.r,C=[[0xc2246e,0xd9408a,0xb01c62],[0xd9543a,0xe67a4a,0xc8432e],[0xf2e6ea,0xf7f0ee,0xe8d3da]][R()<.7?0:R()<.6?1:2],out=[],gr=[];for(let i=0;i<n;i++){const t=R()**1.4,x=s*(p.hx-.35+R()*.75-t*.1),Y=.5-t*3.2+R()*.3,Z=z+(R()-.5)*(2.6-t*1.1),a=R()*6.28,e=R()*2-1,r=.07+R()*.06,u=[cos(a)*r,e*r,sin(a)*r],v=[-sin(a)*r*.6,r*.8,cos(a)*r*.6],o=[x,Y,Z],g=i%4===0;(g?gr:out).push([[o[0]-u[0],o[1]-u[1],o[2]-u[2]],[o[0]+v[0],o[1]+v[1],o[2]+v[2]],[o[0]+u[0],o[1]+u[1],o[2]+u[2]],[o[0]-v[0]*.6,o[1]-v[1]*.6,o[2]-v[2]*.6],g?[0x4f7a35,0x3f6a2c][i&1]:C[floor(R()*3)],0,.8+.2*R(),null])}B.add([...out,...gr],p.x,y,p.z,p.yaw)}
// the Tower of David beside the walls: square Herodian tower, battlements, and the slim round tower
export function citadel(b,side=-1,lat=17){const B=b.bin(),c={x:b.x,z:b.z,yaw:b.yaw},y=b.y,G=b.gy-y-1,S=0xe2cfa6,bat=(x,z,w,d,h)=>K.collect(()=>{K.box(x,G,z,w,h-G,d,S,3);K.box(x,h,z,w+.5,.35,d+.5,0xf0dfba,4);for(const s of[-1,1]){for(let i=0;i<w/1.6;i++)K.box(x-w/2+.8+i*1.6,h+.35,z+s*d/2,.95,1.1,.5,S,3);for(let i=0;i<d/1.6;i++)K.box(x+s*w/2,h+.35,z-d/2+.8+i*1.6,.5,1.1,.95,S,3)}for(let i=0;i<4;i++)for(const s of[-1,1])K.box(x+s*(w/2+.01),h*.35+i*1.2,z+(i-1.5)*d*.2,.04,1.3,.24,0x3a2e22,0)}),put=f=>{const[x,z]=b.at(side*(lat+5),-74,c);B.add(f,x,y,z,b.yaw)};{const[x,z]=b.at(side*(lat+7),-70,c);(b.avoid||(b.avoid=[])).push([x,z,24])}
 put(bat(0,0,11,13,7));put(bat(side*9,-9,8,8,4));put(bat(side*3,14,9,7,2.5));const[x,z]=b.at(side*(lat-3),-56,c),cyl=(r0,r1,h,yy,col,n='ashlar')=>B.geo(new T.CylinderGeometry(r1,r0,h,22),new T.Matrix4().makeTranslation(x,y+yy+h/2,z),col,n);
 cyl(1.9,1.7,16-G,G,0xecdcb6);cyl(2.3,2.3,.5,15.6,0xf4e6c6);for(let i=0;i<12;i++){const a=i*PI/6;B.add(box(cos(a)*2.15,16.1,sin(a)*2.15,.4,.9,.4,0xecdcb6,3),x,y,z)}cyl(1.15,1.05,5,16,0xf0e2c0);cyl(1.4,1.4,.3,21,0xf4e6c6);B.geo(new T.ConeGeometry(1.25,2.6,18),new T.Matrix4().makeTranslation(x,y+22.6,z),0x6e7f78,'bronze')}
