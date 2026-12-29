// node bot.js port levels : an automatic player runs the whole of each route, without drawing
const {chromium}=require('playwright');const [,,port,lv='01234',at='']=process.argv,stops=at?at.split(',').map(Number):[]; // stops: metres of the way to photograph
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
await Promise.all([...lv].map(async l=>{const p=await b.newPage({viewport:stops.length?{width:844,height:390}:{width:320,height:200},deviceScaleFactor:+(process.env.DSF||1)});p.on('pageerror',e=>console.log(l,'ERR',e.message));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0},1:{t:9,k:0},2:{t:9,k:0},3:{t:9,k:0}},taught:1,mute:true}))});
await p.goto(`http://localhost:${port}/index.html`);await p.waitForFunction('window.__ready',null,{timeout:90000});
await p.evaluate(async l=>{const G=__game;window.__nodraw=1;const t0=performance.now();await G.begin(+l);const load=Math.round(performance.now()-t0);const s=G.sim,L=s.L,dt=1/30;const falls=[];let hold=0,n=0,stuck=0,best=0,bt=0,real=0;const gi=L.gi;
 const nxt=()=>{const S=L.S;let i=0;while(i<S.length&&S[i]<s.s+.6)i++;return i};
 window.__run=until=>{window.__nodraw=1;for(;n<30*420&&s.s<until&&(G.state==='play'||G.state==='out');n++){if(G.state==='out'){G.state='play'}G.W.hearts=3;const q=s.along(s.s+3.2),yaw=G.view.yaw,dx=q[0]-s.p[0],dz=q[2]-s.p[2],d=Math.hypot(dx,dz)||1,c=Math.cos(yaw),sn=Math.sin(yaw);
  G.input.x=(dx*c-dz*sn)/d;G.input.z=(dx*sn+dz*c)/d;const on=s.on;if(on?.kind==='real')real++;
  if(s.st==='ground'&&hold<=0&&on){const fx=dx/d,fz=dz/d,ax=s.p[0]+fx*1.1,az=s.p[2]+fz*1.1;let sup=false;for(const o of L.plats){const lx=(ax-o.x)*o.c-(az-o.z)*o.s,lz=(ax-o.x)*o.s+(az-o.z)*o.c;if(Math.abs(lx)<o.hx+.1&&Math.abs(lz)<o.hz+.1){const y=o.y+(o.slope||0)*lz;if(Math.abs(y-s.p[1])<.5||o.kind==='tramp'&&y<s.p[1]+.3)sup=true}}const line=L.lines.some(k=>Math.hypot(k.a[0]-s.p[0],k.a[2]-s.p[2])<4);if(!sup&&!line&&!s.car||on.kind==='real')hold=.42}
  const car=s.car,T=car?.train;
  if(T?.solo){G.input.x=G.input.z=0;if(T.pos>=T.travel-.5){G.input.z=-1;if(hold<=0)hold=.42}}
  else if(car){ // along the roofs of a train: around what stands there, then over to the next train
   const [lx,lz]=s.local(car),i=T.cars.indexOf(car),front=T.cars.at(-1),done=car===front&&lz<-car.hz+4;let tx=0,tz=lz-3;const w=car.ways[0];if(w&&w.z-1.2<lz){tx=w.x}
   if(!done||T.pos>T.travel-14){let X=tx-lx,Z=tz-lz;if(done){const n=L.trains[L.trains.indexOf(T)+1],e=n&&n.cars.map(q=>[Math.hypot(q.x-s.p[0],q.z-s.p[2]),q]).sort((a,b)=>a[0]-b[0])[0][1];if(e&&!(n.track===T.track)){const [u,v]=[e.x-s.p[0],e.z-s.p[2]];X=u*car.c-v*car.s;Z=Math.min(-1,(u*car.s+v*car.c)*.3);if(hold<=0)hold=.42}else if(lz<-car.hz+.9&&T.pos>T.travel-.6&&hold<=0)hold=.42}
    const wx=X*car.c+Z*car.s,wz=-X*car.s+Z*car.c,m=Math.hypot(wx,wz)||1;G.input.x=(wx*c-wz*sn)/m;G.input.z=(wx*sn+wz*c)/m}else G.input.x=G.input.z=0;
   if(hold<=0)for(const k of L.plats)if(k.kind==='crate'&&k.train===T){const u=k.x-s.p[0],v=k.z-s.p[2],a=Math.abs(u*car.c-v*car.s),b=-(u*car.s+v*car.c);if(a<k.hx+.25&&b>0&&b<k.hz+1.5)hold=.42}
   if(!done&&lz<-car.hz+.6&&hold<=0&&car!==front)hold=.2}
  hold-=dt;G.input.jump=hold>0||s.st==='air'&&s.v[1]<-1&&n%2===0&&false;const f=s.falls;G.frame(dt);if(s.falls>f)falls.push([+(s.s).toFixed(0),s.on?.kind]);if(s.s>best+.5){best=s.s;bt=n}else if(n-bt>30*14){stuck++;falls.push(['STUCK',+s.s.toFixed(0),s.p.map(v=>+v.toFixed(1)).join()]);bt=n;const k=s.along(best+7);s.p=[k[0],k[1]+1.5,k[2]];s.v=[0,0,0];s.st='air';s.seg+=1}}
 if(until<1e9){window.__nodraw=0;G.frame(.001);return s.s}
 const end=L.at(0,0);return JSON.stringify({load,state:G.state,t:+(n*dt).toFixed(0),len:+L.S.at(-1).toFixed(0),s:+s.s.toFixed(0),left:L.left(),guide:L.g.length,real:+(real*dt).toFixed(1),falls,roofs:L.realRoofs?.length})};},l);
for(const m of stops){await p.evaluate(m=>__run(m),m);await p.waitForTimeout(1200);await p.evaluate(()=>__game.frame(.001));await p.screenshot({path:`shots/bot${l}-${String(m).padStart(4,'0')}.png`})}
if(!process.env.QUICK)console.log(l,await p.evaluate(()=>__run(1e9)));await p.close()}));await b.close()})()
