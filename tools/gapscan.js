// node gapscan.js levels : the gaps along the way, how wide and how much higher the far side is; the hardest first
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']}),p=await b.newPage({viewport:{width:320,height:200}});
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true}))});await p.goto('http://localhost:8123/');await p.waitForFunction('window.__ready',null,{timeout:90000});
for(const l of process.argv[2].split(','))console.log(l,await p.evaluate(async l=>{window.__nodraw=1;await __game.begin(+l);const s=__game.sim,L=s.L,end=L.S.at(-1),out=[];let y=null,from=0,py=null;
for(let d=1;d<end;d+=.1){const k=s.along(d);let top=null;for(const q of L.plats){const x=k[0]-q.x,z=k[2]-q.z,lx=x*q.c-z*q.s,lz=x*q.s+z*q.c;if(Math.abs(lx)<q.hx&&Math.abs(lz)<q.hz&&q.kind!=='crate'){const t=s.top(q,lx,lz);if(Math.abs(t-k[1])<4&&(top==null||t>top))top=t}}
if(top==null){if(from===0)from=d}else{if(from&&py!=null)out.push([+(from).toFixed(0),+(d-from).toFixed(1),+(top-py).toFixed(1)]);from=0;py=top}}
return JSON.stringify(out.filter(o=>o[1]>.5).sort((a,b)=>(b[1]+b[2]*3)-(a[1]+a[2]*3)).slice(0,6))},l));await b.close()})()
