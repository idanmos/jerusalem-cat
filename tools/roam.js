// roam.js [seconds] [seed] : the free roaming in Nahlaot with a player who runs, jumps and climbs at random. All must be 0 but the
// climbs, the time on roofs and the places seen; `far` stays under 91, `maxstep` under .7, `camIn` (pictures with the camera in a wall) near 0
const {chromium}=require('playwright');const [,,secs=120,seed=1]=process.argv;
(async()=>{const b=await chromium.launch(),p=await b.newPage({viewport:{width:+(process.env.W||390),height:+(process.env.H||700)}});p.on('pageerror',e=>console.log('ERR',e.stack||e));
await p.addInitScript(LV=>{let s=7;Math.random=()=>((s=s*16807%2147483647)/2147483647);window.__stay=1;window.__hold=1;window.__nodraw=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true,pace:2,level:LV}))},+(process.env.DETAIL||0));
await p.goto('http://localhost:8123/');await p.waitForFunction('window.__ready');await p.evaluate(()=>{window.__game.begin(12)});await p.waitForFunction(()=>window.__game.state==='play'&&__game.lev===12);
console.log(await p.evaluate(([secs,seed])=>{let s=seed*7919+3;const r=()=>((s=s*16807%2147483647)/2147483647),G=__game,m=G.sim,L=m.L,o={under:0,inside:0,far:0,climbs:0,lands:0,jumps:0,stuck:0,roof:0,top:0,maxstep:0,nan:0,camIn:0},cells=new Set;let last=[...m.p],still=0,was=false,cam=0;
 for(let i=0;i<secs*60;i++){if(i%45===0){const a=r()*6.28,k=r()<.85?1:0;G.input.x=Math.sin(a)*k*.7;G.input.z=r()<.7?-k:Math.cos(a)*k}G.input.jump=false;if(r()<.03){m.buf=.16;o.jumps++}if(r()<.005&&m.st==='air')m.gliding=true;
  G.frame(1/60);const p=m.p;if(p.some(Number.isNaN)){o.nan++;break}const g=L.ground.at(p[0],p[2]);if(p[1]<g-.3)o.under++;if(!m.climb&&m.solid(p[0],p[1]+.55,p[2]))o.inside++;const d=Math.hypot(p[0]-L.bound.x,p[2]-L.bound.z);o.far=Math.max(o.far,d);if(m.climb&&!was)o.climbs++;was=!!m.climb;if(p[1]>g+2.5&&m.st==='ground')o.roof++;o.top=Math.max(o.top,p[1]-g);
  const st=Math.hypot(p[0]-last[0],p[1]-last[1],p[2]-last[2]);if(st>o.maxstep){o.maxstep=st;o.at=[i,...p.map(v=>+v.toFixed(1)),m.st]}last=[...p];const c=G.cam.position;if(m.solid(c.x,c.y,c.z)){o.camIn++;(o.why||=[]).length<4&&o.why.push([G.view.D.toFixed(2),m.st,!!m.climb,m.wall?1:0])}o.near=(o.near||0)+(G.view.D<1.5);o.yv=Math.max(o.yv||0,Math.abs(G.view.turn));cells.add(Math.round(p[0]/5)+','+Math.round(p[2]/5));
  if(Math.hypot(G.input.x,G.input.z)>.5&&st<.01&&!m.climb)still++;else still=0;if(still===120)o.stuck++}
 o.cells=cells.size;o.poms=G.W.poms;o.kits=G.W.kmask;o.secret=G.W.secret;return JSON.stringify(o)},[+secs,+seed]));
await b.close()})()
