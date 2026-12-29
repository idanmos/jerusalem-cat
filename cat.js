// The cat: a sculpted body (sculpt/cat.py) on a skeleton, covered with real layers of fur, with eyes, whiskers and a kerchief. It looks to -z.
import * as T from './three.js';
const {sin,cos,PI,abs,min,max,exp,hypot}=Math,lerp=(a,b,t)=>a+(b-a)*t,cl=(v,a=0,b=1)=>v<a?a:v>b?b:v;
export const WIND={uT:{value:0},uW:{value:new T.Vector3(.5,0,.3)}},FUR={uF:{value:34}}; // shared by fur, leaves and cloth
export const S=.35; // world size of one decimetre
const NAMES=['hips','spine','chest','neck','head','fl1L','fl2L','fl3L','fl1R','fl2R','fl3R','hl1L','hl2L','hl3L','hl4L','hl1R','hl2R','hl3R','hl4R','t0','t1','t2','t3','t4','t5','earL','earR','cape'];
const J={hips:[0,2.2,1,null],spine:[0,2.2,.2,'hips'],chest:[0,2.2,-.6,'spine'],neck:[0,2.3,-1.25,'chest'],head:[0,2.85,-1.8,'neck']};
for(const[s,k]of[['L',1],['R',-1]]){J['fl1'+s]=[k*.32,2,-.85,'chest'];J['fl2'+s]=[k*.33,1.34,-.6,'fl1'+s];J['fl3'+s]=[k*.31,.5,-.78,'fl2'+s];J['hl1'+s]=[k*.3,1.95,1,'hips'];J['hl2'+s]=[k*.36,1.3,.64,'hl1'+s];J['hl3'+s]=[k*.33,.75,1.36,'hl2'+s];J['hl4'+s]=[k*.33,.2,1.18,'hl3'+s];J['ear'+s]=[k*.25,3.22,-1.95,'head']}
J.cape=[0,2.62,-1.2,'chest'];for(let i=0;i<6;i++)J['t'+i]=[0,2.3,1.55+i*.44,i?'t'+(i-1):'hips'];
const G={};
export const bin=async n=>{const r=await fetch('a/'+n+'.txt');if(!r.ok)throw Error(n);return Uint8Array.from(atob(await r.text()),c=>c.charCodeAt(0)).buffer}; // models travel as text
export async function loadCat(){
 const read=async n=>{const b=await bin(n),h=new DataView(b).getUint32(0,true),m=JSON.parse(new TextDecoder().decode(new Uint8Array(b,4,h))),o=4+h,g=new T.BufferGeometry,at=(k,C,n,norm)=>{if(!m[k])return;g.setAttribute(k,new T.BufferAttribute(new C(b.slice(o+m[k][0],o+m[k][0]+m[k][1]*C.BYTES_PER_ELEMENT)),n,norm))};
  const p=new Int16Array(b.slice(o+m.position[0],o+m.position[0]+m.position[1]*2));g.setAttribute('position',new T.BufferAttribute(Float32Array.from(p,v=>v/6000),3));at('normal',Int8Array,3,true);at('comb',Int8Array,3,true);at('fur',Uint8Array,1,true);at('skinIndex',Uint8Array,4);at('skinWeight',Uint8Array,4,true);g.setIndex(new T.BufferAttribute(new Uint16Array(b.slice(o+m.index[0],o+m.index[0]+m.index[1]*2)),1));
  g.coats=[];for(let i=0;i<(m.coats||0);i++){const q=m['color'+i];g.coats.push(new T.BufferAttribute(new Uint8Array(b.slice(o+q[0],o+q[0]+q[1])),3,true))}return g};
 [G.a,G.b,G.scarf]=await Promise.all(['cat','cat2','scarf'].map(read));
 for(const k of['a','b'])G[k].sets=G[k].coats.map(c=>{const g=new T.BufferGeometry;for(const n in G[k].attributes)g.setAttribute(n,G[k].attributes[n]);g.setIndex(G[k].index);g.setAttribute('coat',c);g.boundingSphere=new T.Sphere(new T.Vector3(0,1.8,0),5);return g});
}
// one layer of the fur. h=0 is the skin, h=1 the tips
const mats=new Map;
function fur(h,freq,rich){const key=h.toFixed(3)+freq+rich;if(mats.has(key))return mats.get(key);
 const m=new T.MeshStandardMaterial({roughness:.78,metalness:0,envMapIntensity:.9});m.uH={value:h};if(h>0)m.alphaToCoverage=true;
 m.onBeforeCompile=s=>{Object.assign(s.uniforms,WIND,FUR,{uH:m.uH});
  s.vertexShader='attribute vec3 comb,coat;attribute float fur;uniform float uH,uT;uniform vec3 uW;varying vec3 vR,vC;varying float vF;\n'+s.vertexShader
   .replace('#include <beginnormal_vertex>','#include <beginnormal_vertex>\nobjectNormal=normalize(objectNormal+comb*uH*.35);')
   .replace('#include <begin_vertex>',`#include <begin_vertex>
    vR=position;vC=coat;vF=fur;float L=fur*.3;float gust=sin(uT*3.1+position.z*2.4+position.y*1.7)*.5+sin(uT*7.3+position.x*5.+position.z*4.)*.25;
    vec3 lean=comb*.95+vec3(0.,-.22,0.)+vec3(gust*.16,gust*.1,.12*gust);
    transformed+=normal*L*uH*(1.-.42*uH)+lean*L*uH*uH*.85;`);
  s.fragmentShader='uniform float uH,uF;varying vec3 vR,vC;varying float vF;\nfloat h31(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}\n'+s.fragmentShader
   .replace('#include <color_fragment>',`vec3 c=vC*vC*(vC*.305306011+.682171111)+vC*.012522878;
    float tone=1.;{vec3 q=vR*uF,i=floor(q),f=fract(q)-.5;float r=h31(i);vec3 j=vec3(h31(i+7.1),h31(i+3.7),h31(i+11.3))-.5;float d=length(f-j*.45);tone=.8+.4*r;
     ${h>0?`float len=.55+.45*h31(i+19.7);float t=uH/len;if(vF<.02||t>1.||d>mix(.66,.2,t))discard;`:''}
     float fine=h31(floor(vR*uF*2.7));tone*=.9+.2*fine;}
    float deep=mix(1.,mix(.42,1.18,uH),smoothstep(.02,.3,vF));diffuseColor.rgb*=c*tone*deep;`)
   .replace('#include <roughnessmap_fragment>','#include <roughnessmap_fragment>\nroughnessFactor=mix(.46,.8,smoothstep(.0,.08,vF));')
   .replace('#include <opaque_fragment>','float rim=pow(1.-saturate(dot(normal,normalize(vViewPosition))),3.);outgoingLight+=diffuseColor.rgb*rim*(directionalLights[0].color*.16+.12)*smoothstep(.02,.2,vF);\n#include <opaque_fragment>')};
 m.customProgramCacheKey=()=>h>0?'fur':'skin';mats.set(key,m);return m}
let eyeM;const eyeMat=()=>{if(eyeM)return eyeM;const f=(iris)=>{const m=new T.MeshPhysicalMaterial({roughness:.06,envMapIntensity:1.7,clearcoat:1,clearcoatRoughness:.03});
  m.onBeforeCompile=s=>{s.uniforms.uI={value:new T.Color(iris)};s.vertexShader='varying vec3 vO;\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvO=normal;');
   s.fragmentShader='varying vec3 vO;uniform vec3 uI;\nfloat h2(float n){return fract(sin(n)*43758.5);}\n'+s.fragmentShader.replace('#include <color_fragment>',`vec3 o=normalize(vO);vec2 q=o.xy/max(.35,-o.z);float r=length(q),a=atan(q.y,q.x);float n=h2(floor(a*26.))*.5+h2(floor(a*57.))*.5;
    vec3 c=mix(uI*1.25,uI*vec3(.62,.8,.7),smoothstep(.2,.75,r))*(.72+.5*n);c=mix(c,vec3(.78,.62,.2),smoothstep(.5,.28,r)*.55);c*=mix(.75,1.15,smoothstep(.5,-.5,q.y));float pup=length(q/vec2(.47,.53));c*=smoothstep(.9,1.14,pup)*.985+.015;c=mix(c,vec3(.10,.055,.03),smoothstep(.86,1.12,r)*.85);if(o.z>-.05)c=vec3(.08,.045,.03);c+=vec3(1.,.96,.9)*(smoothstep(.17,.11,length(q-vec2(.2,.27)))*.95+smoothstep(.09,.05,length(q-vec2(-.17,-.2)))*.4);diffuseColor.rgb=c;`)
    .replace('#include <opaque_fragment>','outgoingLight+=diffuseColor.rgb*.22;\n#include <opaque_fragment>')};return m};return eyeM=[f(0xb98f34),f(0x86a558),f(0xc48a30),f(0x6fa3b8)]};
let whG;function whiskers(){if(whG)return whG;const p=[];const add=(a,b,c,w)=>{let P=null;for(let i=0;i<=7;i++){const t=i/7,q=[0,1,2].map(k=>a[k]*(1-t)*(1-t)+2*b[k]*t*(1-t)+c[k]*t*t),r=w*(1-t*.92);if(P)for(const[o,u]of[[[0,r,0],[0,P[1],0]],[[0,0,r],[0,0,P[1]]]]){const A=P[0].map((v,k)=>v-u[k]),B=P[0].map((v,k)=>v+u[k]),C=q.map((v,k)=>v-o[k]),D=q.map((v,k)=>v+o[k]);p.push(...A,...B,...C,...C,...B,...D)}P=[q,r]}};
 for(const s of[-1,1]){for(let i=0;i<9;i++){const y=2.755+(i%3)*.032,z=-2.56+floor3(i)*.045,l=.46+.24*((i*7)%5)/5,u=(i%3-1)*.24;add([s*.13,y,z+.05],[s*(.12+l*.55),y+.05+u*.4,z-.09],[s*(.12+l),y-.12+u,z+.16+.1*(i%2)],.0036)}for(let i=0;i<3;i++)add([s*(.14+i*.03),3.14,-2.26],[s*(.17+i*.06),3.3,-2.33],[s*(.24+i*.08),3.42-.03*i,-2.24],.003)}
 whG=new T.BufferGeometry;whG.setAttribute('position',new T.Float32BufferAttribute(p,3));whG.computeVertexNormals();return whG}
const floor3=i=>Math.floor(i/3);
let scarfM;const V=new T.Vector3;

export function makeCat({coat=0,scarf=true,kit=false,layers=16,low=false,shadow=true}={}){
 const g=new T.Group,root=new T.Group,B={};g.add(root);root.scale.setScalar(S);
 for(const n of NAMES){const[x,y,z,p]=J[n],b=B[n]=new T.Bone;b.name=n;const q=p?J[p]:[0,0,0];b.position.set(x-q[0],y-q[1],z-q[2]);b.home=b.position.clone();(p?B[p]:root).add(b)}
 root.updateMatrixWorld(true);const inv=NAMES.map(n=>new T.Matrix4().makeTranslation(-J[n][0],-J[n][1],-J[n][2])),sk=new T.Skeleton(NAMES.map(n=>B[n]),inv),geo=(low||kit?G.b:G.a).sets[coat],coatG=G.b.sets[coat],freq=kit||low?15:19;
 const skin=(ge,m)=>{const q=new T.SkinnedMesh(ge,m);q.bind(sk,new T.Matrix4);q.boundingSphere=geo.boundingSphere;root.add(q);return q};
 const base=skin(geo,fur(0,freq));base.receiveShadow=true;const shells=[];for(let i=1;i<=layers;i++){const q=skin(coatG,fur(i/layers,freq));q.receiveShadow=true;q.renderOrder=i;shells.push(q)}
 shells.at(-1).castShadow=shadow; // the coat has a third of the body's points and throws the same shadow
 for(const s of[-1,1]){const e=new T.Mesh(new T.SphereGeometry(.1365,28,20),eyeMat()[[0,1,2,3,1][coat]]);e.position.set(s*.18-J.head[0],2.965-J.head[1],-2.33-J.head[2]);e.rotation.y=-s*.24;B.head.add(e);(g.eyes||(g.eyes=[])).push(e)}
 if(!low){const w=new T.Mesh(whiskers(),new T.MeshStandardMaterial({color:0xfffaf0,roughness:.4,side:T.DoubleSide}));w.position.set(0,-J.head[1],-J.head[2]);B.head.add(w)}
 let sc;if(scarf){scarfM||(scarfM=new T.MeshStandardMaterial({color:0xa81e26,roughness:.86,side:T.DoubleSide}));sc=skin(G.scarf,scarfM);sc.castShadow=true;sc.receiveShadow=true}
 if(kit){B.head.scale.setScalar(1.3);for(const s of['L','R'])B['ear'+s].scale.setScalar(.88);root.scale.set(S*.52,S*.5,S*.46);for(let i=0;i<6;i++)B['t'+i].scale.setScalar(i?.97:.8)}
 const len=kit?.5:1;let ph=Math.random()*6,sit=0,air=0,cl_=0,run=0,sq=0,sv=0,pit=0,bank=0,fly=0,lx=0,ly=0,tw=[0,0,0,0,0,0],tu=[0,0,0,0,0,0],yaw0=null,look=[0,0],cape=0,blink=2+Math.random()*3,ear=0,nap=0,rear=0,paw=0,call=0,breath=Math.random()*6,was=false,heat=0,glad=0,side=0,nod=0,sway=[0,0,0,0,0,0],rise=[0,0,0,0,0,0],earY=[0,0],earN=[0,0],earT=1;
 // a joint that swings past its place and settles, like something with weight
 const spring=(x,v,i,to,stiff,damp,dt)=>{v[i]+=((to-x[i])*stiff*stiff-2*damp*stiff*v[i])*dt;x[i]+=v[i]*dt};
 const paws=['fl3L','fl3R','hl4L','hl4R','hl3L','hl3R'],off=[[0,-.5,-.24],[0,-.5,-.24],[0,-.2,-.2],[0,-.2,-.2],[0,-.02,.1],[0,-.02,.1]];
 const R=(n,x,y=0,z=0)=>B[n].rotation.set(x,y,z);
 return{g,B,root,shells,scarf:sc,squash(v){sv+=v},
  detail(n){shells.forEach((q,i)=>q.visible=i%n===0||i===shells.length-1)},
  pose(dt,o){const sp=o.speed||0,t=o.t||0,k=(r)=>1-exp(-dt*r);
   run=lerp(run,cl(sp/8.2),k(10));const walk=cl(sp/2.2),gal=cl((run-.34)/.3);ph+=dt*(sp>.15?lerp(5.5,14.2,run)*(kit?1.35:1)*(gal>.5?1:1.25):0);
   const inAir=o.st==='air'&&!o.climbing;air=lerp(air,inAir?1:0,k(inAir?16:20));cl_=lerp(cl_,o.climbing||o.scratch?1:0,k(o.scratch?7:14));nap=lerp(nap,o.nap?1:0,k(2.6));paw=lerp(paw,o.paw||0,k(18));call=lerp(call,o.call?1:0,k(12));fly=lerp(fly,inAir&&o.gliding?1:0,k(inAir?6:14));sit=lerp(sit,o.sit?1:0,k(5));
   sv+=(-sq*210-sv*17)*dt;sq=cl(sq+sv*dt,-.3,.3);heat=lerp(heat,run,dt*(run>heat?.25:.12));breath+=dt*(1.7+run*4+heat*7);glad=lerp(glad,o.glad?1-cl(run*1.6):0,k(3));
   // leaving the ground pulls the tail down behind the body, landing throws it up
   if(inAir!==was){was=inAir;for(let i=0;i<6;i++)rise[i]+=inAir?1.6:-(2.2+i*.8)*cl(-(o.vy??0)/9,.35,1);if(!inAir)ear=.35}
   const m=(1-air)*(1-cl_)*(1-sit),A=(walk*(1-gal)*.42+gal*.92)*m,fx=gal*m;
   const turn=yaw0==null||o.yaw==null?0:((o.yaw-yaw0+PI*5)%(2*PI)-PI)/max(dt,.004);if(o.yaw!=null)yaw0=o.yaw;
   // spine: the gallop folds and stretches it, a turn bends it to the side
   const bend=sin(ph)*.24*fx,ri=o.vy!=null?cl(o.vy/10,-1,1):0;pit=lerp(pit,o.climbing?1.32:o.scratch?1.12:inAir?lerp(ri*.24,.1+.05*sin(t*1.7),fly):0,k(9));
   const sP=sit*.7;side=lerp(side,cl(turn*.075,-.42,.42)*(1-sit),k(7));side=lerp(side,1.35,nap*k(9));rear=lerp(rear,o.scratch?1:0,k(7));R('hips',pit+sP-bend*.55-.05*sit,-side*.45,sin(ph)*.035*walk*(1-gal));R('spine',bend+sit*.1+air*.08,side*.55,0);R('chest',bend*.75-sit*.17-air*.06,side*.6,-sin(ph)*.03*walk*(1-gal));
   const br=1+(.012+.018*heat*(1-run))*sin(breath);B.chest.scale.set(br,br,1);B.spine.scale.set(1+.016*sin(breath-.5),1+.01*sin(breath-.5),1);
   // gliding, the cat flies like a hero: one paw stretched ahead, the other held to the chest, the hind legs straight behind
   const top=1-abs(ri); // the top of a jump: front paws folded, hind legs trailing
   const hero=(jump,glide)=>air*lerp(jump,glide+.05*sin(t*2.1),fly);
   // legs. phase: walk is a four-beat step, the gallop gathers the front and then the hind pair
   const leg=(n,s,off,front)=>{const q=ph+off,c=sin(q),li=max(0,cos(q));
    if(front){const a=c*A*1.02+.06*m,fl=li*(walk*.75*(1-gal)+gal*1.45)*m;let u=a-fl*.12,f=-fl*.95+max(0,-c)*.1*A,p=fl*-.7+c*.18*A;
     const lead=s==='R';u+=hero(lerp(.45,.62,ri*.5+.5)+.35*top,lead?1.5:.2);f+=hero(lerp(-.15,-.8,ri*.5+.5)-.75*top,lead?-.4:-1.6);p+=hero(lerp(.25,-.55,ri*.5+.5),lead?-.3:-.9);
     if(cl_>.01){const w=sin(t*13+(s==='L'?0:PI));u=lerp(u,1.5+.62*w,cl_);f=lerp(f,-.35-.5*max(0,-w),cl_);p=lerp(p,.35,cl_)}
     if(o.st==='line'){u+=.1*sin(t*3+(s==='L'?1:0));}
     u+=sit*(-.6);f+=sit*.06;p+=sit*-.06;R('fl1'+s,u-(pit)*(1-cl_)*.0,0,(s==='L'?1:-1)*(.02+air*.05));R('fl2'+s,f);R('fl3'+s,p-(o.climbing?0:pit*.25));
     if(nap>.01){R('fl1'+s,lerp(u,1.25,nap),0,(s==='L'?1:-1)*.05);R('fl2'+s,lerp(f,-2.1,nap));R('fl3'+s,lerp(p,1.1,nap))}
     if(paw>.01&&s==='L'){R('fl1L',lerp(u,1.35,paw));R('fl2L',lerp(f,-.5,paw));R('fl3L',lerp(p,.5,paw))}}
    else{const a=c*A*.98-.02*m,fl=li*(walk*.55*(1-gal)+gal*1.15)*m;let u=a+fl*.5,f=-fl*.85+c*.1*A,p=fl*.75-c*.15*A;
     u+=hero(lerp(.3,-.55,ri*.5+.5)-.45*top,s==='R'?-1.3:-1.15);f+=hero(lerp(-.35,.35,ri*.5+.5),.3);p+=hero(lerp(.1,-.5,ri*.5+.5),-.45);
     if(cl_>.01){const w=sin(t*13+(s==='L'?PI:0));u=lerp(u,.35+.5*w,cl_);f=lerp(f,-.5-.25*w,cl_);p=lerp(p,.35,cl_)}
     u+=sit*.42;f+=sit*-1.62;p+=sit*1.72;R('hl1'+s,u,(s==='L'?-1:1)*sit*.22,(s==='L'?1:-1)*(sit*.13+air*.05));R('hl2'+s,f);R('hl3'+s,p);R('hl4'+s,-(sit*1.12)-.35*max(0,-c)*A+.2*li*A);
     if(rear>.01){R('hl1'+s,lerp(u,-.62,rear),0,(s==='L'?-1:1)*.08*rear);R('hl2'+s,lerp(f,-.62,rear));R('hl3'+s,lerp(p,.5,rear));R('hl4'+s,-.35*rear)} // standing up, on both hind feet
     if(nap>.01){R('hl1'+s,lerp(u,1.3,nap),0,0);R('hl2'+s,lerp(f,-2.05,nap));R('hl3'+s,lerp(p,1.95,nap));R('hl4'+s,-1.2*nap)}}};
   const lag=gal*.55;leg('f','L',0,true);leg('f','R',lerp(PI,lag,gal),true);leg('h','L',lerp(PI*.5,PI*.95,gal),false);leg('h','R',lerp(PI*1.5,PI*.95+lag*.8,gal),false);
   // head: steady while the body works, looks where it goes
   bank=lerp(bank,cl(turn*.05,-.35,.35)*run,k(8));
   const idle=1-cl(sp*2);let hx=o.look?cl(o.look[0],-1,1):sin(t*.43)*.35*idle+sin(t*.17+2)*.3*idle,hy=o.look?cl(o.look[1],-.5,.6):sin(t*.31)*.08*idle;nod=lerp(nod,inAir&&!o.gliding?(ri<0?ri*.42:ri*.16):0,k(7));look[0]=lerp(look[0],cl(hx+cl(turn*.06,-.5,.5),-1.1,1.1),k(5));look[1]=lerp(look[1],hy+nod,k(6));
   const body=pit*(1-cl_*.45)+sP*1;R('neck',-body*.42-bend*.9+look[1]*.4+run*-.12*m+sit*.12+call*.35-nap*.75,look[0]*.45+nap*.5,0);R('head',-body*.4-bend*.55+look[1]*.6+run*.14*m-sit*.02+call*.3-nap*.25,look[0]*.6+nap*.45,-bank*.4+sin(t*.23)*.05*idle);
   // ears, eyes
   ear=max(0,ear-dt);if(ear<=0&&Math.random()<dt*.25)ear=.35;const tk=sin(ear/.35*PI*2)*.25*(ear>0?1:0),back=.28*run+.35*air;
   // each ear listens for itself, and both turn to what the eyes have found
   if((earT-=dt)<0){earT=.5+Math.random()*1.8;earN[Math.random()<.5?0:1]=o.look?look[0]*.5:(Math.random()-.5)*1.1}
   for(const i of[0,1])earY[i]=lerp(earY[i],earN[i]*(1-run*.7)*(1-air),k(13));
   R('earL',-back,-.1*back+earY[0],-.12*back+tk);R('earR',-back,.1*back+earY[1],.12*back-tk*.3);
   blink-=dt;const bl=blink<.09?1:0;if(blink<0)blink=1.6+Math.random()*4;g.eyes.forEach(e=>e.scale.y=1-.8*nap);
   // tail: each joint follows the one before it, with weight and wind
   const wind=sin(t*2.3)*.06+sin(t*5.1)*.03;let py=cl(turn*-.075,-.5,.5),px;for(let i=0;i<6;i++){const want=-nap*[.3,.45,.55,.6,.55,.5][i]+sin(t*1.5+i*.75)*.13*(1-run*.55)+sin(ph*.5-i*.6)*.1*run+py+wind*.4;spring(tw,sway,i,want+sin(t*2.7+i)*(i>3?.2:.04)*glad,13-i*1.1,.42,dt);tw[i]=cl(tw[i],-.9,.9);py=tw[i]*.55;
    const up=o.st==='line'?.18*sin(t*2+i):0,rest=[-.62,.12,.26,.3,.28,.24][i],r2=[.12,.02,.04,.05,.06,.06][i],r3=[-.2,.1,.12,.1,.08,.06][i];px=lerp(lerp(rest*(.65+.12*sin(t*.8)),r2+sin(ph-i*.55)*.11*fx,run),lerp(r3-ri*.16,[-.1,.03,.05,.05,.04,.03][i]+sin(t*3.4-i*.8)*.06,fly),air);px=lerp(px,[-.75,.18,.1,.05,0,0][i],sit*.9);px=lerp(px,.15,cl_);px=lerp(px,[-1.15,-.16,-.08,.06,.26,.42][i],glad*(1-air)*(1-sit)); // up, with a hook at its end: a cat that is glad
    spring(tu,rise,i,px+up,14-i*.9,.5,dt);tu[i]=cl(tu[i],-1.4,1.1);if(nap>.01)tu[i]=lerp(tu[i],[.42,.05,-.05,-.1,-.1,-.1][i],nap*k(8));R('t'+i,tu[i]+(i===0?-0*pit:0),tw[i]+(sit>.3?[.35,.45,.5,.5,.45,.4][i]*sit:0),0)}
   {const f=cl(sp/9),fl=sin(t*13)*.10*f+sin(t*21+1)*.05*f+sin(t*2.6)*.03;cape=lerp(cape,-(f*.42+air*(o.vy<0?.75:.12)),k(8));R('cape',cape+fl,0,sin(t*9)*.07*f+turn*-.01)}
   root.scale.y=(kit?S*.5:S)*(1+sq*.8);root.scale.x=root.scale.x;root.rotation.z=.3*nap+bank-fly*(cl(o.side||0,-1,1)*.55+.05*sin(t*1.3));
   // put the lowest paw on the ground
   root.position.y=0;B.hips.position.copy(B.hips.home);
   if(!inAir&&!o.climbing){g.updateWorldMatrix(true,true);let lo=1e9;for(let i=0;i<6;i++){V.set(...off[i]).applyMatrix4(B[paws[i]].matrixWorld);lo=min(lo,V.y)}const w=g.getWorldPosition(V).y;const d=(lo-w)/g.scale.y,want=-d+(gal*m)*max(0,sin(ph*1+1.1))*.05;this.gy=lerp(this.gy??want,want,k(26));root.position.y=this.gy-nap*.3}else{this.gy=lerp(this.gy??0,o.climbing?.12:0,k(12));root.position.y=this.gy;root.position.z=o.climbing?.12:0}
   if(!o.climbing)root.position.z=0}}}
