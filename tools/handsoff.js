// node handsoff.js levels : nobody touches anything. The cat may run and fall, but must never rise or change its line by itself.
// Then the joystick: ahead, let go, aside; how fast it starts and how far it slides.
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
for(const l of process.argv[2].split(',')){const p=await b.newPage({viewport:{width:320,height:200}});p.on('pageerror',e=>console.log(l,'ERR',e.message));await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,taughtStick:1,mute:true}))});
await p.goto('http://localhost:8123/');await p.waitForFunction('window.__ready',null,{timeout:90000});
console.log(l,await p.evaluate(async l=>{window.__nodraw=1;const G=__game;await G.begin(+l);const s=G.sim,L=s.L,P=G.pilot,rise=[],side=[];let best=0,bt=0,ly=0,off=null;
for(let n=0;n<30*400&&s.s<L.S.at(-1)-12;n++){if(G.state==='out')G.state='play';G.W.hearts=3;const st=s.st,on=s.on;G.frame(1/30);
 if(s.st!=='carry'&&st!=='carry'&&s.st!=='line'&&st!=='line'&&s.v[1]>1.2)rise.push(Math.round(s.s)+':'+(on?.kind||'air')+' '+s.v[1].toFixed(1));
 if(P.lane&&s.st==='ground')side.push(Math.round(s.s));
 if(s.s>best+.5){best=s.s;bt=n}else if(n-bt>45){bt=n;best+=2;const k=s.along(best);s.p=[k[0],k[1]+1,k[2]];s.v=[0,0,0];s.st='air';s.on=null}}
return JSON.stringify({rises:[...new Set(rise)].slice(0,14),lanes:side.length})},l));
console.log(l,'stick',await p.evaluate(async l=>{document.querySelector('.ctl').click();const G=__game;await G.begin(+l);const s=G.sim,o=[],I=G.input,run=(sec,x,z)=>{for(let n=0;n<sec*60;n++){I.x=x;I.z=z;G.frame(1/60)}},v=()=>Math.hypot(s.v[0],s.v[2]),off=()=>G.pilot.side?.off??0;
run(1.5,0,0);const s0=s.s;run(.25,0,-1);o.push('v .25s '+v().toFixed(1));run(.25,0,-1);o.push('v .5s '+v().toFixed(1));const a=s.s;let t=0;while(v()>.1&&t<2){run(1/60,0,0);t+=1/60}o.push('stop '+t.toFixed(2)+'s '+(s.s-a).toFixed(1)+'m');
const b0=off();run(.3,1,0);o.push('aside .3s '+(off()-b0).toFixed(2)+'m');const c=off();run(1,0,0);o.push('then '+(off()-c).toFixed(2));run(.6,0,-.5);o.push('half push '+v().toFixed(1));run(.4,0,1);o.push('back '+v().toFixed(1)+' s '+(s.s-s0).toFixed(1));return o.join(', ')},l));await p.close()}await b.close()})()
