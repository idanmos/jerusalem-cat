// The cat's movement: run, jump, glide, climb, slide on lines and awnings, bounce. No drawing here.
import {inside} from './city.js';
import {outside} from './course.js';
import {linePt,clamp,lerp} from './world.js';
const {sin,cos,abs,hypot,min,max,sqrt,sign}=Math;
// a jump asked for this long (seconds) before landing still counts
const EARLY=.25;
const RUN=8.5,JUMP=7.6,G_UP=13,G_CUT=18,G_DOWN=17,R=.34;
export const HANG=2.35;
const EARTH={kind:'real',x:0,z:0,y:0,hx:1e6,hz:1e6,c:1,s:0,yaw:0,slope:0,b:-99};

export class Sim{
 constructor(L){this.L=L;this.p=[0,0,0];this.v=[0,0,0];this.face=0;this.reset()}
 reset(){const r=this.L.route,q=this.L.plats[0];this.p=[q.x+q.s*4,q.y,q.z+q.c*4];this.v=[0,0,0];this.face=q.yaw;this.st='air';this.on=null;this.safe=[...this.p];this.coyote=0;this.buf=0;this.soar=false;this.boost=0;this.glide=0;this.cool=0;this.time=0;this.falls=0;this.home=null;this.wind=null;this.seg=0;this.s=0;this.far=-1;this.held=0;this.up=this.ladder=this.blocked=null;this.small=false;this.events=[];this.prevJump=false;this.groundY=q.y}
 ev(t,o){this.events.push({t,...o})}
 local(q){const dx=this.p[0]-q.x,dz=this.p[2]-q.z;return[dx*q.c-dz*q.s,dx*q.s+dz*q.c]}
 top(q,lx,lz){if(q.kind==='dome'){const d=hypot(lx,lz)/q.r;return d<1?q.y+q.r*sqrt(1-d*d)*.98:-1e9}
  return min(q.peak??1e9,q.y+(q.slope||0)*lz+(q.dip||0))}

 // the car under the cat: he may stand on it, or on something it carries
 get car(){const q=this.st==='ground'?this.on:null;return q?.train?q.car||q:null}
 // on a train the cat's speed is counted from the car, so a train that starts or stops never throws him
 step(dt,inp){const q=this.car;if(this.L.trains)this.rail(dt,q);this.move(dt,inp);
  const n=this.car;if(q?.train!==n?.train){for(const[t,k]of[[q,1],[n,-1]])if(t){const v=t.train.v*k;this.v[0]-=t.s*v;this.v[2]-=t.c*v}if(n&&!n.train.met){n.train.met=1;this.ev('train',{q:n.train})}}
  // a jump from a train keeps the train's speed
  this.wind=n?[-n.s*n.train.v,-n.c*n.train.v]:this.st==='air'?this.wind:null}
 rail(dt,on){const back=this.home;if(back)this.safe=this.spot(back);
  for(const t of this.L.trains){const p=this.p,rider=on?.train===t?{car:on,x:p[0],y:p[1],z:p[2]}:null;t.step(dt,rider);if(rider){p[0]=rider.x;p[1]=rider.y;p[2]=rider.z}}}
 // is there a roof right below, so close that a press means the next jump?
 // will the cat touch a roof within that time? The fall is followed step by step: near the end of a roof it lands before it would have run off
 landing(){const p=this.p,v=this.v;if(v[1]>-1)return false;for(let t=EARLY/6;t<EARLY+.001;t+=EARLY/6){const low=p[1]+v[1]*t-(this.gliding?0:G_DOWN*t*t/2);if(this.L.plats.some(q=>{const x=p[0]+v[0]*t-q.x,z=p[2]+v[2]*t-q.z,lx=x*q.c-z*q.s,lz=x*q.s+z*q.c;if(abs(lx)>q.hx||abs(lz)>q.hz)return false;const y=this.top(q,lx,lz);return y<p[1]+.3&&low<y}))return true}return false}
 // is there something to jump over right ahead? Such a jump often ends in the gap behind it, so it is helped a little further to the next roof, or held back to land before the edge
 hurdle(){const p=this.p,v=this.v,l=hypot(v[0],v[2])||1;return this.L.plats.some(q=>{const x=q.x-p[0],z=q.z-p[2],f=(x*v[0]+z*v[2])/l;return q.kind==='crate'&&!q.train&&abs(q.y-p[1]-.8)<.6&&f>0&&f<q.hz+5.5&&abs(x*v[2]-z*v[0])/l<q.hx+.3})}
 // the place to come back to, on a car that may be moving
 spot({car:q,lx,lz}){return[q.x+lx*q.c+lz*q.s,this.top(q,lx,lz),q.z-lx*q.s+lz*q.c]}
 move(dt,inp){ // inp: x,z = wished direction in the world (length 0..1), jump = held, press = asked for just now
  const p=this.p,v=this.v;this.time+=dt;this.cool=max(0,this.cool-dt);this.boost=max(0,this.boost-dt);
  const press=inp.press||inp.jump&&!this.prevJump;this.prevJump=inp.jump;inp.press=false;if(press)this.buf=EARLY;else this.buf=max(0,this.buf-dt);
  if(this.st==='carry'){for(const l of this.L.lines)l.at=l.sw=l.sv=0;this.ct+=dt/.7;const t=clamp(this.ct),e=t*t*(3-2*t);for(let i=0;i<3;i++)p[i]=lerp(this.cf[i],this.safe[i],e);p[1]+=sin(t*Math.PI)*2.4;if(t>=1){this.st='air';v[0]=v[1]=v[2]=0;this.p=[...this.safe];this.ev('set')}this.track();return}
  if(this.st==='line'){this.go=0;this.onLine(dt,inp);this.track();return}
  let m=hypot(inp.x,inp.z);const wx=m>0?inp.x/m:0,wz=m>0?inp.z/m:0;{const q=clamp((m-.1)/.86);m=q*(.35+.65*q)}  // the stick is analogue: a small push is a slow walk
  const fast=this.boost>0,go=this.go=clamp((this.go||0)+(m>.9&&hypot(this.v[0],this.v[2])>RUN*.8?dt/1.1*(this.st==='air'?0:1):-dt*2.5)),top=(fast?13.2:RUN+go*1.6)*m*(inp.pace||1)*(inp.speed??1)*(this.small?.6:1),ground=this.st==='ground',slide=ground&&this.on?.kind==='slide';
  // run
  const acc=(inp.hand?ground?(m?17:18):(m?20:3):inp.auto&&m?(ground?75:48):ground?(m?42:36):(m?21:4))*dt;let tx=wx*top,tz=wz*top;if(!ground&&this.wind){tx+=this.wind[0];tz+=this.wind[1]}
  if(slide){const q=this.on;tx=-q.s*12.5+wx*3;tz=-q.c*12.5+wz*3}
  const dx=tx-v[0],dz=tz-v[2],dl=hypot(dx,dz)||1,a=min(1,acc/dl);v[0]+=dx*a;v[2]+=dz*a;
  const sp=hypot(v[0],v[2]),led=inp.auto&&m>0&&v[0]*wx+v[2]*wz<sp*.6; // a cat that runs by itself looks where it is going, also when a wall throws it back
  if(led)this.face=turnTo(this.face,Math.atan2(-wx,-wz),9*dt);else if(sp>.6){const[ax,az]=inp.ahead||[0,0];this.face=turnTo(this.face,Math.atan2(-v[0]-ax*7,-v[2]-az*7),(ground?10:6)*dt)} // crossing over, the cat still looks mostly ahead
  // jump
  this.coyote=ground?.13:max(0,this.coyote-dt);
  // three jumps in a row, each right after landing: the third is a little higher
  if(ground)this.rest=(this.rest||0)+dt;
  if(ground){this.up=null;this.small=this.leapt=false;this.spring=this.on?.kind==='tramp'?this.on:null}
  if(this.buf>0&&this.ladder){this.up=this.ladder;this.leapt=true;this.buf=0;this.ev('jump',{n:1})}
  else if(this.buf>0&&this.coyote>0&&this.spring){const q=this.spring;this.spring=null;v[1]=12.2;this.leapt=true;this.buf=this.coyote=0;this.st='air';this.on=null;this.glide=this.L.L.glide||1.05;q.fx.k=1;this.ev('bounce',{q})}
  // from a standstill in front of something low: a hop just over it, which does not carry the cat off the far edge
  else if(this.buf>0&&this.blocked){v[1]=sqrt(2*G_UP*(this.blocked.y-p[1]+.3));this.small=this.leapt=true;this.buf=this.coyote=0;this.st='air';this.on=null;this.glide=this.L.L.glide||1.05;this.ev('jump',{n:1})}
  else if(this.buf>0&&this.coyote>0){this.from=this.hurdle()?this.on:null;this.combo=this.rest<.24&&hypot(v[0],v[2])>4?(this.combo||0)%3+1:1;v[1]=JUMP*[1,1,1.02,1.07][this.combo];this.leapt=true;this.rest=0;this.buf=0;this.coyote=0;this.st='air';this.on=null;this.glide=this.L.L.glide||1.05;this.ev('jump',{n:this.combo})}
  else if(press&&this.st==='air'&&!this.landing()){this.soar=true;this.ev('soar')} // a second press, in the air: glide from here on
  if(this.st!=='air'||inp.dive)this.soar=false;
  // climb
  this.climbing=false;this.ladder=this.blocked=null;
  // gravity and glide
  if(this.st==='air'){
   this.gliding=false;
   if((inp.jump&&!this.buf||this.soar)&&v[1]<-1.2&&this.glide>0){if(!this.wasGl)this.ev('glide');this.gliding=true;this.glide-=dt;v[1]=lerp(v[1],-1.6,min(1,dt*7))}
   else v[1]-=(v[1]>0?(inp.jump?G_UP:G_CUT):G_DOWN)*dt;
   if(inp.dive)v[1]=min(v[1],-15);
   this.wasGl=this.gliding;v[1]=max(v[1],-24);
   if(!inp.free)this.assist(dt,m)
  }else this.gliding=false;
  const oldY=p[1];p[0]+=v[0]*dt;p[1]+=v[1]*dt;p[2]+=v[2]*dt;this.keep(dt);
  this.collide(oldY,dt,inp,m,wx,wz);
  this.zones(dt,inp);
  const wet=this.L.ground.water(p[0],p[2]);
  if(wet!==null&&this.p[1]<wet-.05||this.p[1]<this.floor()){this.ev(wet!==null?'splash':'fall',{y:wet});this.falls++;this.st='carry';this.ct=0;this.cf=[...p];this.gliding=false}
  this.track();
 }
 // the cat stays on the course: it slows down softly towards the edge, and does not go over it
 keep(dt){const p=this.p,v=this.v,C=this.L.course,ahead=outside(C,p[0]+v[0]*.12,p[2]+v[2]*.12);if(!ahead)return;
  const brake=(o,k)=>{const n=v[0]*o.x+v[2]*o.z;if(n>0){v[0]-=o.x*n*k;v[2]-=o.z*n*k}};brake(ahead,min(1,dt*14));
  const o=outside(C,p[0],p[2]);if(o){const k=min(o.d,max(.06,o.d*min(1,dt*20)));p[0]-=o.x*k;p[2]-=o.z*k;brake(o,1)}}
 // how fast steps come up under a cat that runs over them: they catch it also while it still rises
 climbs(q){return q.kind==='steps'?max(0,q.slope*(this.v[0]*q.s+this.v[2]*q.c)):0}
 floor(){const r=this.L.route,a=r[max(0,this.seg-1)][1],b=r[min(r.length-1,this.seg+2)][1];return min(a,b,this.safe[1])-7}

 collide(oldY,dt,inp,m,wx,wz){
  const p=this.p,v=this.v,auto=inp.auto;let best=null,by=-1e9;const was=this.st;
  for(const q of this.L.plats){
   if(abs(p[0]-q.x)>12+q.hz||abs(p[2]-q.z)>12+q.hz)continue;
   let [lx,lz]=this.local(q);const ex=q.hx+.18,ez=q.hz+.18;
   if(abs(lx)<ex&&abs(lz)<ez){const t=this.top(q,lx,clamp(lz,-q.hz,q.hz));if(t<-1e8)continue;
    const step=q.kind==='dome'?.9:was==='ground'?.5:.25;
    if(p[1]<=t+(was==='ground'&&v[1]<=0?.3:0)&&max(oldY,p[1])>=t-step&&v[1]<=.01+(q.kind==='dome'&&was==='ground'?1:0)+this.climbs(q)){if(t>by){by=t;best=q}continue}
   }
   if(q.thin||q.kind==='dome'||q.kind==='deck')continue;
   // walls
   const t=this.top(q,lx,clamp(lz,-q.hz,q.hz))-(q.dip||0);if(p[1]>t-.12||p[1]+.6<q.b)continue;const hx=q.hx+R,hz=q.hz+R;if(abs(lx)>=hx||abs(lz)>=hz)continue;
   const px=hx-abs(lx),pz=hz-abs(lz);let nx=0,nz=0;if(px<pz){nx=sign(lx);lx=nx*hx}else{nz=sign(lz);lz=nz*hz}
   p[0]=q.x+lx*q.c+lz*q.s;p[2]=q.z-lx*q.s+lz*q.c;
   const wnx=nx*q.c+nz*q.s,wnz=-nx*q.s+nz*q.c,into=-(wx*wnx+wz*wnz)*m,vn=v[0]*wnx+v[2]*wnz;if(vn<0){v[0]-=vn*wnx;v[2]-=vn*wnz}
   if(into>.3){const need=t-p[1];
    // a wall never lifts the cat: it waits there until the player jumps, or goes round
    if(q.climb&&nz>0&&this.up===q){this.climbing=true;v[1]=5.6;v[0]*=.5;v[2]*=.5;this.st='air';this.on=null;this.glide=0;this.face=turnTo(this.face,Math.atan2(wnx,wnz),16*dt);if(need<.7)v[1]=6.5}
    else if(need<.3){p[1]=t+.01;v[1]=max(v[1],0)} // a kerb
    else if(this.leapt&&need<1){if(v[1]<sqrt(2*G_DOWN*(need+.25)))v[1]=sqrt(2*G_DOWN*(need+.25))*.92;this.st='air';this.on=null} // the front paws have the edge already
    else if(was==='ground'){if(q.climb&&nz>0)this.ladder=q;if(q.climb&&nz>0||need<2||this.on?.kind==='tramp')this.blocked=q}}
  }
  // at the end of the way the cat stops in front of the house, however far it jumped
  {const q=this.L.goal;if(q&&q.stop!=null&&p[1]>q.y-1){const[lx,lz]=this.local(q);if(abs(lx)<q.hx+1&&lz<q.stop&&lz>-q.hz-1){const d=q.stop-lz;p[0]+=d*q.s;p[2]+=d*q.c;const vn=v[0]*q.s+v[2]*q.c;if(vn<0){v[0]-=vn*q.s;v[2]-=vn*q.c}}}}
  // battlements keep the cat on the wall walk
  for(const q of this.L.plats)if(q.guard){const[lx,lz]=this.local(q),e=q.hx-.12,y=this.top(q,lx,lz);if(abs(lz)<q.hz&&abs(lx)>e&&abs(lx)<q.hx+.7&&p[1]>y-.2&&p[1]<y+.8){const d=clamp(lx,-e,e)-lx;p[0]+=d*q.c;p[2]-=d*q.s;const vn=v[0]*q.c-v[2]*q.s;if(vn*d<0){v[0]-=vn*q.c;v[2]+=vn*q.s}}}
  // the real roofs around the way hold the cat too
  if(!best&&v[1]<=0&&this.L.realRoofs)for(const r of this.L.realRoofs){if(p[1]>r.y+.02||max(oldY,p[1])<r.y-.3||hypot(p[0]-r.cx,p[2]-r.cz)>r.r||r.y<by||!inside(r.p,p[0],p[2]))continue;by=r.y;best=r.q||(r.q={kind:'real',x:r.cx,z:r.cz,y:r.y,hx:99,hz:99,c:1,s:0,yaw:0,slope:0,b:-99})}
  // in the open country so does the ground itself
  if(!best&&v[1]<=0&&(this.L.L.skin||this.L.L.street)&&this.L.ground.water(p[0],p[2])===null){const y=this.L.ground.at(p[0],p[2]);if(p[1]<=y+(was==='ground'?.35:.02)){by=y;best=EARTH}}
  // an awning just missed still catches the cat, and then holds it just as far out
  if(!best&&(was==='air'?v[1]<-1:this.on?.kind==='tramp'&&v[1]<=0))for(const q of this.L.plats)if(q.kind==='tramp'&&p[1]<q.y+.02&&p[1]>q.y-.6){const[lx,lz]=this.local(q);if(abs(lx)<q.hx+.6&&abs(lz)<q.hz+.6){best=q;by=q.y}}
  if(auto&&this.astray(dt,m))return;
  this.lost=this.on?.kind==='real'?(this.lost||0)+dt:best&&best.kind!=='real'?0:this.lost||0;if(this.lost>(this.L.L.street?3:1.6)){this.lost=0;this.ev('lift');this.st='carry';this.ct=0;this.cf=[...p];return}
  if(best&&v[1]<=1+this.climbs(best)){
   if(best.kind==='tramp'&&this.on!==best)best.fx.k=.35; // the cloth gives a little; it throws the cat only when the player jumps
   if(was==='air'&&v[1]<-3)this.ev('land',{v:-v[1],q:best});
   p[1]=by;v[1]=0;this.st='ground';this.on=best;this.glide=this.L.L.glide||1.05;this.groundY=by;
   if(best.kind==='stone'&&this.lastStone!==best){this.lastStone=best;best.fx.k=1;this.ev('stone',{q:best})}if(best.kind!=='stone')this.lastStone=null;
   if(best.kind==='roof'||best.kind==='stone'){const [lx,lz]=this.local(best),k=min(1.1,best.hx*.6),X=clamp(lx,-best.hx+k,best.hx-k),Z=clamp(lz+(auto?3.2:0),-best.hz+k,best.hz-k);this.home=null;this.safe=[best.x+X*best.c+Z*best.s,best.y,best.z-X*best.s+Z*best.c]}
   if(best.kind==='car')this.home={car:best,lx:0,lz:clamp(this.local(best)[1],-best.hz+1,best.hz-1)}
  }else if(this.st==='ground'){this.st='air';this.on=null;this.glide=this.L.L.glide||1.05}
 }
 // A cat that runs by itself never wanders: when it is under the way or beside it, or held up, the dove sets it down further on
 astray(dt,m){const p=this.p,under=this.on?.kind==='real'&&!this.home&&(p[1]<this.along(this.s)[1]-1||this.off>4.5);
  if(this.s>this.far+.4||this.climbing||this.blocked||m<.1||this.car||this.on?.side||this.L.fx.some(f=>f.in)){this.far=this.s;this.held=0}else this.held+=dt;
  this.low=under?(this.low||0)+dt:0;
  if(this.low<.2&&this.held<1.8)return false;
  this.low=this.held=0;this.safe=this.onward()||this.safe;this.ev('lift');this.st='carry';this.ct=0;this.cf=[...p];return true}
 // the next place on the way with room to land and run
 onward(){const on=q=>this.L.plats.some(o=>{if(o.kind==='crate'||o.kind==='dome'||o.side)return false;const x=q[0]-o.x,z=q[2]-o.z,a=x*o.c-z*o.s,b=x*o.s+z*o.c;return abs(a)<o.hx&&abs(b)<o.hz&&abs(o.y+(o.slope||0)*b-q[1])<.6});
  for(let s=this.s+1;s<min(this.s+40,this.L.S.at(-1));s++){const a=this.along(s),b=this.along(s+3);if(on(a)&&on(b))return a}return null}
 // Generous jumps: a landing that would fall just short of a roof is carried a little further ahead, never to the side.
 assist(dt,m){const p=this.p,v=this.v;if(v[1]>3||this.climbing)return;const sp=hypot(v[0],v[2]);if(sp<3)return;const fx=v[0]/sp,fz=v[2]/sp;const over=this.from;let bd=over?3.8:1.5,bx=0,bz=0;const g=this.gliding?0:G_DOWN;
  for(const q of this.L.plats){if(q.kind==='dome'||q.kind==='crate')continue;const y=q.y;if(p[1]<y-.1||hypot(p[0]-q.x,p[2]-q.z)>q.hx+q.hz+9)continue;
   const h=p[1]-y,t=g?(v[1]+sqrt(max(0,v[1]*v[1]+2*g*h)))/g:min(1.2,h/1.7);const w=(q.train?.v||0)*t,X=p[0]+v[0]*t+q.s*w-q.x,Z=p[2]+v[2]*t+q.c*w-q.z,lx=X*q.c-Z*q.s,lz=X*q.s+Z*q.c;
   const e=q===over?1.2:.35,ox=lx-clamp(lx,-q.hx+.35,q.hx-.35),oz=lz-clamp(lz,-q.hz+e,q.hz-e),d=hypot(ox,oz)+(e>1&&oz?.9:0);if(d<.01)return;
   if(d<bd){const wx=-(ox*q.c+oz*q.s),wz=-(-ox*q.s+oz*q.c);if(q===over||(wx*v[0]+wz*v[2])>-.5*d*hypot(v[0],v[2])||m<.1){bd=d;const k=1/max(t,.18);bx=wx*k;bz=wz*k}}}
  const on=clamp(bx*fx+bz*fz,-2.5,over?4:3)*min(1,dt*9);v[0]+=fx*on;v[2]+=fz*on}
 // The basket: it hangs HANG below the rope, rolls down it, and swings to the side the player leans.
 onLine(dt,inp){const l=this.ln,f=[(l.b[0]-l.a[0])/l.len,(l.b[2]-l.a[2])/l.len],lean=clamp(-inp.x*f[1]+inp.z*f[0],-1,1);
  this.lv=lerp(this.lv,11.5,dt*1.3);this.lt=min(1,this.lt+this.lv*dt/l.len);l.at=this.lt;l.wait=.7;
  l.sv+=(lean*9.5-l.sw*13-l.sv*2.1)*dt;l.sw=clamp(l.sw+l.sv*dt,-.85,.85);
  l.bv+=(-l.by*150-l.bv*9)*dt;l.by+=l.bv*dt;const q=linePt(l,this.lt),o=this.lo,k=Math.exp(-dt*6);for(let i=0;i<3;i++)o[i]*=k;const S=sin(l.sw)*HANG;
  this.p=[q[0]-f[1]*S+o[0],q[1]+l.by+HANG*(1-cos(l.sw))+o[1],q[2]+f[0]*S+o[2]];this.face=turnTo(this.face,Math.atan2(-f[0],-f[1]),12*dt);
  const hop=this.leapt=this.buf>0;if(hop||this.lt>=1){const w=l.sv*HANG*.35,g=hop?8:6.6;this.buf=0;this.st='air';this.on=null;this.cool=.6;this.v=[f[0]*g-f[1]*w*.6,hop?JUMP:2.2,f[1]*g+f[0]*w*.6];this.glide=this.L.L.glide||1.05;l.bv=2;this.ev(hop?'jump':'fling',{l,n:1});l.k=1}}
 zones(dt,inp){const p=this.p,v=this.v;
  for(const l of this.L.lines){l.at??=0;l.by??=0;l.bv??=0;if(this.st!=='line'||this.ln!==l){l.bv+=(-l.by*150-l.bv*9)*dt;l.by+=l.bv*dt}l.sw??=0;l.sv??=0;
   if((l.wait=(l.wait||0)-dt)<0)l.at=max(0,l.at-dt*(this.st==='carry'?60:12)/l.len);l.sv+=(-l.sw*13-l.sv*1.6)*dt;l.sw+=l.sv*dt;
   if(this.cool)continue;const ax=l.b[0]-l.a[0],az=l.b[2]-l.a[2],q=linePt(l,l.at),dx=p[0]-q[0],dy=p[1]-q[1],dz=p[2]-q[2],al=(dx*ax+dz*az)/l.len;
   if(l.at<.8&&abs(al)<1.15&&abs(dx*az-dz*ax)/l.len<2.6&&dy<3.4&&dy>-1.6&&(al>-.75||this.st==='air')&&v[0]*ax+v[2]*az>-1){this.st='line';this.on=null;this.ln=l;this.lt=l.at;this.lo=[dx,dy,dz];this.lv=max(3.5,hypot(v[0],v[2])*.6);l.sv+=clamp((-dx*az+dz*ax)/l.len,-1,1);l.bv=-2.6;this.gliding=false;this.ev('line');return}}
  for(const f of this.L.fx){
   if(f.t==='carpet'&&this.st==='ground'&&abs(p[1]-f.y)<.6){const dx=p[0]-f.x,dz=p[2]-f.z,c=cos(f.yaw),s=sin(f.yaw);if(abs(dx*c-dz*s)<f.hx&&abs(dx*s+dz*c)<f.hz){if(this.boost<.8)this.ev('boost');this.boost=1.5}}
   else if(f.t==='ring'&&!(f.cd>0)){const dx=p[0]-f.x,dz=p[2]-f.z;if(hypot(dx,dz)<2.4&&abs(p[1]+.5-f.y)<3){const h=hypot(v[0],v[2])||1,s=max(h,9.6)/h;v[0]*=s;v[2]*=s;v[1]=JUMP;this.st='air';this.on=null;this.glide=this.L.L.glide||1.05;f.cd=1.2;f.k=1;this.ev('ring')}}
   else if(f.t==='ring')f.cd-=dt;
   else if(f.t==='jar'||f.t==='solid'){const dx=p[0]-f.x,dz=p[2]-f.z,d=hypot(dx,dz),r=f.r+.26;if(d<r&&p[1]>f.y-.3&&p[1]<f.y+.75){const nx=dx/(d||1),nz=dz/(d||1),vn=-(v[0]*nx+v[2]*nz);p[0]=f.x+nx*r;p[2]=f.z+nz*r;if(vn>0){v[0]+=nx*vn;v[2]+=nz*vn;if(f.t==='jar'&&vn>1.2&&!(f.hot>0)){f.hot=.35;f.wx=(f.wx||0)-nx*min(vn,9)*.55;f.wz=(f.wz||0)-nz*min(vn,9)*.55;this.ev('clink',{v:vn})}}}if(f.hot>0)f.hot-=dt}
   else if(f.t==='wind'){const d=hypot(p[0]-f.x,p[2]-f.z);if(d<2.7&&p[1]>f.y-3&&p[1]<f.y+f.h){v[1]=min(11,v[1]+48*dt);this.go=0;this.st='air';this.on=null;this.glide=this.L.L.glide||1.05;if(!f.in)this.ev('wind');f.in=1}else f.in=0}}}
 track(){const r=this.L.route,S=this.L.S;let b=1e9;for(let i=max(0,this.seg-3);i<min(r.length-1,this.seg+4);i++){const a=r[i],c=r[i+1],x=c[0]-a[0],z=c[2]-a[2],l=x*x+z*z||1,t=clamp(((this.p[0]-a[0])*x+(this.p[2]-a[2])*z)/l),d=hypot(this.p[0]-a[0]-x*t,this.p[2]-a[2]-z*t);if(d<b){b=d;this.seg=i;this.s=lerp(S[i],S[i+1],t)}}this.off=b}
 along(s){const S=this.L.S,r=this.L.route;let i=this.seg;while(i<S.length-2&&S[i+1]<s)i++;while(i>0&&S[i]>s)i--;const t=(s-S[i])/((S[i+1]-S[i])||1);return[0,1,2].map(k=>r[i][k]+(r[i+1][k]-r[i][k])*min(1,t))}
}
export function turnTo(a,b,k){let d=(b-a)%(2*Math.PI);if(d>Math.PI)d-=2*Math.PI;if(d<-Math.PI)d+=2*Math.PI;return a+d*min(1,k)}
