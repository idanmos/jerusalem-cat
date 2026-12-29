// node press.js port : real key events. Is every space press answered? On the ground, just before landing, twice in the air, and held
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const p=await b.newPage({viewport:{width:320,height:200}});p.on('pageerror',e=>console.log('ERR',e.message));await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true}))});
await p.goto(`http://localhost:${process.argv[2]||8123}/index.html`);await p.waitForFunction('window.__ready',null,{timeout:90000});
console.log(process.argv[2],await p.evaluate(async()=>{window.__nodraw=1;const G=__game,o={};await G.begin(1);const s=G.sim,ev=[],E=s.ev.bind(s);s.ev=(t,d)=>{ev.push(t);return E(t,d)};
const down=()=>dispatchEvent(new KeyboardEvent('keydown',{code:'Space',cancelable:true})),up=()=>dispatchEvent(new KeyboardEvent('keyup',{code:'Space'})),tap=()=>{down();up()};
const flat=[...s.L.plats].filter(q=>q.kind==='roof'&&!q.slope).sort((a,b)=>b.hz-a.hz)[0];
const put=()=>{G.state='play';G.W.hearts=3;for(let i=0;i<40;i++)G.frame(1/60);s.p=[flat.x-flat.s*0,flat.y+.02,flat.z];s.v=[0,0,0];s.st='air';ev.length=0;for(let i=0;i<4;i++)G.frame(1/60);ev.length=0};
const fps=1/60,air=()=>{let n=0;while(s.st==='air'&&n<400){G.frame(fps);n++}return n*fps};
let c=0;for(let i=0;i<20;i++){put();tap();G.frame(fps);G.frame(fps);if(ev.includes('jump'))c++}o['tap on the ground']=c+'/20';
put();tap();G.frame(fps);const T=air();o['one jump lasts']=+T.toFixed(2);
const under=()=>Math.max(-1e9,...s.L.plats.map(q=>{const x=s.p[0]-q.x,z=s.p[2]-q.z,lx=x*q.c-z*q.s,lz=x*q.s+z*q.c;return Math.abs(lx)<q.hx&&Math.abs(lz)<q.hz?s.top(q,lx,lz):-1e9}).filter(y=>y<s.p[1]+.2));
const why=[];for(const e of[.05,.1,.15,.2,.24]){c=0;let m=0;for(let i=0;i<20;i++){put();for(let k=0;k<i;k++)G.frame(fps);down();G.frame(fps);up();let k=0,hit=false;for(;k<200;k++){G.frame(fps);const h=s.p[1]-under();if(s.st==='air'&&s.v[1]<-1&&h<-s.v[1]*e+10.5*e*e){hit=true;break}if(s.st!=='air'&&k>5)break}if(!hit)continue;m++;ev.length=0;tap();for(let t=0;t<e+.12;t+=fps)G.frame(fps);if(ev.includes('jump'))c++;else why.push([e,s.st,ev.join('/'),+s.v[1].toFixed(1)].join(' '))}o[`again ${e}s before landing`]=c+'/'+m}o.why=why.slice(0,8);
for(const w of[.1,.3,.5]){put();tap();for(let t=0;t<w;t+=fps)G.frame(fps);tap();const n=air();o[`second tap after ${w}s: glide`]=ev.includes('glide')+' '+(w+n).toFixed(2)+'s'}
put();down();G.frame(fps);const n=air();up();o['held: glide']=ev.includes('glide')+' '+n.toFixed(2)+'s';return JSON.stringify(o,null,1)}));await b.close()})()
