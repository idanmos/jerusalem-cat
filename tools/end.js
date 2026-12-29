// node end.js port out : run into the end of every route in several ways and report where the cat stops
const {chromium}=require('playwright');const [,,port,out]=process.argv;
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
await Promise.all([0,1,2].map(async l=>{const p=await b.newPage({viewport:{width:844,height:390}});p.on('pageerror',e=>console.log(l,'ERR',e.message));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{},taught:1,mute:true}))});
await p.goto(`http://localhost:${port}/index.html`);await p.waitForFunction('window.__ready',null,{timeout:90000});
const r=await p.evaluate(async l=>{const G=__game;window.__nodraw=1;const res=[];for(const[j,vv,gl]of[[0,7.7,.35],[.3,9.4,.6],[.2,9.4,3],[.4,13.2,.6],[.3,13.2,3]]){await G.begin(l);const s=G.sim,L=s.L,g=L.goal,q=L.plats.filter(q=>q.kind==='roof'&&!q.side).at(-2);
 s.p=[q.x+q.s*q.hz*.6,q.y,q.z+q.c*q.hz*.6];s.v=[-q.s*vv,0,-q.c*vv];s.go=vv>8?1:0;s.boost=vv>12?3:0;s.face=q.yaw;s.st='ground';s.on=q;s.seg=0;let b=1e9;L.route.forEach((r,i)=>{const d=Math.hypot(r[0]-s.p[0],r[2]-s.p[2]);if(d<b){b=d;s.seg=Math.max(0,i-1)}});s.track();G.view.yaw=q.yaw;
 let hold=0,n=0;for(;n<260&&G.state==='play';n++){const lz=s.local(q)[1];G.input.z=-1;if(s.st==='ground'&&s.on===q&&lz<-q.hz+.9+j*3)hold=gl;G.input.jump=hold>0;hold-=.033;G.frame(.033)}
 const at=s.local(g).map(v=>+v.toFixed(2));for(let i=0;i<120;i++)G.frame(.033);res.push([j,G.state,n,at,s.local(g).map(v=>+v.toFixed(2)),+(s.p[1]-g.y).toFixed(2),g.hz])}window.__nodraw=0;G.frame(.016);return JSON.stringify(res)},l);
await p.evaluate(()=>{document.querySelector('#iris').style.display='none';__game.frame(.001)});await p.screenshot({path:`${out}-${l}.png`});console.log(l,r);await p.close()}));await b.close()})()
