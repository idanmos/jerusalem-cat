// node still.js prefix level:s,s level:s : the same pictures every time (fixed chance, fixed clock), to compare two versions
const {chromium}=require('playwright');const [,,pre,...L]=process.argv;
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
for(const a of L){const [l,at]=a.split(':'),p=await b.newPage({viewport:{width:393,height:700},deviceScaleFactor:1.5});p.on('pageerror',e=>console.log('ERR',e.message));
await p.addInitScript(()=>{let a=7;Math.random=()=>{a=(a*16807)%2147483647;return a/2147483647};window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0},1:{t:9,k:0},2:{t:9,k:0},3:{t:9,k:0}},taught:2,mute:true}))});
await p.goto(`http://localhost:8123/index.html`);await p.waitForFunction('window.__ready',null,{timeout:90000});await p.evaluate(l=>__game.begin(+l),l);await p.waitForTimeout(800);
for(const s of at.split(',').map(Number)){await p.evaluate(s=>{const {sim,frame}=__game;let i=0;while(i<sim.L.S.length-1&&sim.L.S[i]<s)i++;const q=sim.L.route[i];sim.p=[q[0],q[1]+.3,q[2]];sim.v=[0,0,0];sim.st='air';sim.seg=i;sim.track();window.__nodraw=1;for(let k=0;k<90;k++)frame(1/60);window.__nodraw=0;frame(1/60);frame(1/60)},s);
await p.waitForTimeout(500);await p.evaluate(()=>{__game.frame(0);__game.frame(0)});await p.screenshot({path:`shots/${pre}-${l}-${s}.png`})}await p.close()}
await b.close()})()
