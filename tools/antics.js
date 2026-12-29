// node antics.js levels : a run through every place that presses the button of nonsense wherever something is offered.
// Prints what the cat did, how often it did not get there, and whether it went on running afterwards
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch(),p=await b.newPage({viewport:{width:390,height:600}});p.on('pageerror',e=>console.log('ERR',e.message.slice(0,300)));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;window.__nodraw=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true}))});await p.goto('http://localhost:8123/');await p.waitForFunction('window.__ready');
for(const l of process.argv[2].split(','))console.log(l,await p.evaluate(async l=>{const G=__game;await G.begin(+l);const A=G.W.antics,m=G.sim,L=m.L,o={spots:A.spots.length,did:{},gaveUp:0,falls:0,stuck:0};const button=document.querySelector('#antic');
for(const q of A.spots){const i=L.route.findIndex(r=>Math.hypot(r[0]-q.x,r[2]-q.z)<6&&Math.abs(r[1]-q.y)<.3);if(i<0)continue;m.p=[L.route[i][0],q.y+.05,L.route[i][2]];m.v=[0,0,0];m.st='ground';m.seg=i;m.track();let k=0,pressed=0;const f=m.falls;
 for(;k<900;k++){G.state='play';G.W.hearts=3;if(!pressed&&A.near(m)){button.dispatchEvent(new PointerEvent('pointerdown',{pointerId:1,bubbles:true}));pressed=1}const was=A.now;if(was?.t>2&&was.spot.kind==='nap')G.input.jump=true;G.frame(1/60);G.input.jump=false;if(was&&!A.now){if(was.there)o.did[was.spot.kind]=(o.did[was.spot.kind]||0)+1;else o.gaveUp++;break}}
 const s=m.s;for(let j=0;j<120;j++){G.state='play';G.frame(1/60)}if(m.s-s<3&&!m.blocked&&!G.pilot.waiting)o.stuck++;o.falls+=m.falls-f}
return JSON.stringify(o)},l));await b.close()})()
