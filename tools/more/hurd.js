// node bot.js port levels : an automatic player runs the whole of each route, without drawing
const {chromium}=require('playwright');const [,,port,lv='01234',at='']=process.argv,stops=at?at.split(',').map(Number):[]; // stops: metres of the way to photograph
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
await Promise.all((lv.includes(',')?lv.split(',').filter(Boolean):[...lv]).map(async l=>{const p=await b.newPage({viewport:stops.length?{width:844,height:390}:{width:320,height:200},deviceScaleFactor:+(process.env.DSF||1)});p.on('pageerror',e=>console.log(l,'ERR',e.message));
await p.addInitScript(STICK=>{window.STICK=STICK;window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true,stick:STICK}))},!!process.env.STICK);
await p.goto(`http://localhost:${port}/index.html`);await p.waitForFunction('window.__ready',null,{timeout:90000});
await p.evaluate(async l=>{const G=__game;window.__nodraw=1;const t0=performance.now();await G.begin(+l);const load=Math.round(performance.now()-t0);const s=G.sim,L=s.L,dt=1/30;const falls=[];let hold=0,n=0,stuck=0,best=0,bt=0,real=0;const gi=L.gi;
 const nxt=()=>{const S=L.S;let i=0;while(i<S.length&&S[i]<s.s+.6)i++;return i};

 const steer=()=>{const P=G.pilot,car=s.car;  if(car&&!car.train.solo){const [,lz]=s.local(car),w=car.ways[0];P.lane=w&&w.z-1.2<lz&&Math.abs(w.x)>.2?Math.sign(w.x)*2.1:0}
  else if(s.st!=='line'){const q=s.along(s.s+3.2),a=P.t===undefined?[q[0],q[2]]:P.ahead(2.8),n=P.t===undefined?[q[0],q[2]+1]:P.ahead(3.8),x=n[0]-a[0],z=n[1]-a[1],m=Math.hypot(x,z)||1;const off=((q[0]-a[0])*-z+(q[2]-a[1])*x)/m;P.lane=Math.abs(off)<.7?0:Math.sign(off)*2.1}
};
 const trials=steer=>{const done=new Set,out=window.OUT=[];const snap=o=>{const r={};for(const k in o){const v=o[k];if(typeof v!=='function')r[k]=Array.isArray(v)?[...v]:v}return r};const put=(o,r)=>{for(const k in o)if(!(k in r)&&typeof o[k]!=='function')delete o[k];for(const k in r)o[k]=Array.isArray(r[k])?[...r[k]]:r[k]};
  return L=>{if(s.st!=='ground'||!s.on||s.on.train)return;const l=Math.hypot(s.v[0],s.v[2]);if(l<5)return;const fx=s.v[0]/l,fz=s.v[2]/l;
   for(const q of L.plats){if(q.kind!=='crate'||q.train||done.has(q)||q.y-s.p[1]>1.25||q.y-s.p[1]<.2)continue;const u=q.x-s.p[0],v=q.z-s.p[2],f=u*fx+v*fz-q.hz,sd=Math.abs(u*fz-v*fx);if(f<0||f>4.2||sd>q.hx+.2)continue;done.add(q);
    const S=snap(s),P=snap(G.pilot),I=snap(G.input),r=[];
    for(const d of[.8,1.3,1.9,2.5])for(const h of[.08,.2,.45]){put(s,S);put(G.pilot,P);put(G.input,I);const f0=s.falls;let pr=-1,res='ok',last=s.on;for(let i=0;i<30*3.2;i++){steer();if(window.STICK)G.input.z=-1;const uu=q.x-s.p[0],vv=q.z-s.p[2],l2=Math.hypot(s.v[0],s.v[2])||1,ff=(uu*s.v[0]+vv*s.v[2])/l2-q.hz;if(pr<0&&ff<d)pr=0;G.input.jump=pr>=0&&pr<h;if(pr>=0)pr+=1/30;G.W.hearts=3;G.frame(1/30);if(G.state==='out')G.state='play';if(s.falls>f0){res='FALL';break}if(pr>h+.1&&s.st==='ground'){res=s.on===last?((()=>{const [,z]=s.local(last),dir=Math.sign(-(s.v[0]*last.s+s.v[2]*last.c)),left=last.hz+z*dir;return left<3?'EDGE':'roof'})()):s.on===q?'top':'next';break}}r.push(res)}
    put(s,S);put(G.pilot,P);put(G.input,I);window.__stay=1;G.state='play';out.push([+s.s.toFixed(0),q.h||+(q.y-s.p[1]).toFixed(2),r.filter(x=>x==='FALL').length,r.join(' ')])}}};
 window.__run=until=>{window.__nodraw=1;for(;n<30*420&&s.s<until&&(G.state==='play'||G.state==='out');n++){if(G.state==='out'){G.state='play'}G.W.hearts=3;const P=G.pilot,on=s.on,car=s.car;if(on?.kind==='real')real++;
  // the bot has a finger and a jump button, like the player: it picks the side and the moment
  window.TR||=trials(steer);TR(L);steer();
  if(s.st==='ground'&&hold<=0&&on){const l=Math.hypot(s.v[0],s.v[2])||1,fx=s.v[0]/l,fz=s.v[2]/l,ax=s.p[0]+fx*1.1,az=s.p[2]+fz*1.1;let sup=false;for(const o of L.plats){const lx=(ax-o.x)*o.c-(az-o.z)*o.s,lz=(ax-o.x)*o.s+(az-o.z)*o.c;if(Math.abs(lx)<o.hx+.1&&Math.abs(lz)<o.hz+.1){const y=o.y+(o.slope||0)*lz;if(Math.abs(y-s.p[1])<.5||o.kind==='tramp'&&y<s.p[1]+.3)sup=true}}const line=L.lines.some(k=>Math.hypot(k.a[0]-s.p[0],k.a[2]-s.p[2])<4);if(l>2&&!sup&&!line&&!car||on.kind==='real'||P.waiting||s.blocked)hold=.42;
   if(car)for(const k of L.plats)if(k.kind==='crate'&&k.train===car.train){const u=k.x-s.p[0],v=k.z-s.p[2],a=Math.abs(u*car.c-v*car.s),b=-(u*car.s+v*car.c);if(a<k.hx+.25&&b>0&&b<k.hz+1.5)hold=.42}}
  hold-=dt;if(window.STICK)G.input.z=-1;G.input.jump=hold>0||s.st==='air'&&s.v[1]<-1&&n%2===0&&false;const f=s.falls;G.frame(dt);if(s.falls>f)falls.push([+(s.s).toFixed(0),s.on?.kind]);if(s.s>best+.5){best=s.s;bt=n}else if(n-bt>30*14){stuck++;falls.push(['STUCK',+s.s.toFixed(0),s.p.map(v=>+v.toFixed(1)).join()]);bt=n;const k=s.along(best+7);s.p=[k[0],k[1]+1.5,k[2]];s.v=[0,0,0];s.st='air';s.seg+=1}}
 if(until<1e9){window.__nodraw=0;G.frame(.001);return s.s}
 const end=L.at(0,0);return JSON.stringify({OUT,load,state:G.state,t:+(n*dt).toFixed(0),len:+L.S.at(-1).toFixed(0),s:+s.s.toFixed(0),left:L.left(),guide:L.g.length,real:+(real*dt).toFixed(1),falls,roofs:L.realRoofs?.length})};},l);
for(const m of stops){await p.evaluate(m=>__run(m),m);await p.waitForTimeout(1200);await p.evaluate(()=>__game.frame(.001));await p.screenshot({path:`shots/bot${l}-${String(m).padStart(4,'0')}.png`})}
if(!process.env.QUICK)console.log(l,await p.evaluate(()=>__run(1e9)));await p.close()}));await b.close()})()
