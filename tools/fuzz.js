// node tools/fuzz.js levels : a player who does anything at all with the joystick and the button, for four minutes in every place.
// Tells of errors, of numbers that broke, of rises nobody asked for, of jerks of the camera, and of places the cat cannot leave
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
await Promise.all((process.argv[2]||'0').split(',').filter(Boolean).map(async l=>{const p=await b.newPage({viewport:{width:320,height:200}}),errs=new Set;p.on('pageerror',e=>errs.add(e.message.slice(0,200)));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;window.__nodraw=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true,stick:true}))});await p.goto(`http://localhost:${process.env.PORT||8123}/index.html`);await p.waitForFunction('window.__ready',null,{timeout:90000});
console.log(l,await p.evaluate(async([l,seed])=>{const G=__game;await G.begin(+l);const s=G.sim,C=G.cam,dt=1/60,ev=[],E=s.ev.bind(s);let sd=seed;const r=()=>((sd=sd*16807%2147483647)/2147483647);s.ev=(t,d)=>{ev.push(t);return E(t,d)};
 const o={rise:[],jerk:[],still:[],nan:0,falls:0};let free=0,x=0,z=-1,hold=0,n=0,last=null,turn=0,best=0,bt=0,ask=9;const D=C.position.clone(),dir=()=>C.getWorldDirection(D.clone());
 for(;n<60*240&&G.state!=='end';n++){if(G.state==='out')G.state='play';if(G.state!=='play')break;G.W.hearts=3;
  if(n%40===0){const q=r();[x,z]=q<.6?[(r()-.5)*.6,-1]:q<.75?[r()*2-1,-r()]:q<.85?[0,1]:q<.92?[0,0]:[Math.sign(r()-.5),0]}
  if(hold>0)hold--;else if(r()<.03)hold=2+r()*40|0;const j=hold>0;if(j&&!G.input.jump)ask=0;else ask+=dt;
  G.input.x=x;G.input.z=z;G.input.jump=j;ev.length=0;const y=s.p[1],st=s.st,f=s.falls,wasOn=s.on;G.frame(dt);
  if(!s.p.every(Number.isFinite)||!Number.isFinite(C.position.x+C.quaternion.x)){o.nan++;break}
  if(s.falls>f){o.falls++;free=1.5}if(ev.some(e=>/bounce|wind|ring|lift|line/.test(e))||s.st==='line'||s.st==='carry'||s.climbing)free=1.2;free-=dt;
  if(st==='ground'&&s.v[1]>2.5&&s.st==='air'&&ask>.4&&free<=0)o.rise.push(s.s.toFixed(0)+' '+(wasOn?.kind||'')+' '+ev.join('/'));
  const d=dir();if(last){const a=d.angleTo(last)*57.3;if(Math.abs(a-turn)>.9&&free<=0&&s.st!=='carry')o.jerk.push(s.s.toFixed(0)+' '+s.st+' '+(a-turn).toFixed(1));turn=a}last=d;
  if(s.s>best+.5||s.s<best-6){best=s.s;bt=n}else if(n-bt>60*25){o.still.push(s.s.toFixed(0)+' '+s.p.map(v=>v.toFixed(1)));bt=n;const k=s.along(best+9);s.p=[k[0],k[1]+1.5,k[2]];s.v=[0,0,0];s.st='air';free=2}}
 const c=a=>a.length+(a.length?' ['+a.slice(0,6).join(' | ')+']':'');return `${G.state} at ${s.s.toFixed(0)} of ${s.L.S.at(-1).toFixed(0)} m, falls ${o.falls}, broken numbers ${o.nan}, rises ${c(o.rise)}, camera jerks ${c(o.jerk)}, stuck ${c(o.still)}`},[l,+process.env.SEED||11]),[...errs].join(' | '));await p.close()}));await b.close()})()
