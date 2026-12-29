// node tools/tilt.js level : steering by tilt with made-up readings: held three ways, a slow lean, a trembling hand, a refusal
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']}),p=await b.newPage({viewport:{width:390,height:720},hasTouch:true});p.on('pageerror',e=>console.log('ERR',e.message.slice(0,300)));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;window.__nodraw=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,taughtStick:1,taughtTilt:1,mute:true,stick:true}))});
await p.goto(`http://localhost:${process.env.PORT||8123}/index.html`);await p.waitForFunction('window.__ready',null,{timeout:90000});
console.log(await p.evaluate(async l=>{const G=__game,o=[],RAD=Math.PI/180,zz=n=>new Promise(r=>setTimeout(r,n)),btn=document.querySelector('.pick.tilt'),say=btn.lastElementChild;
 let ask='granted',beta=45,gamma=0,sends=true;window.DeviceOrientationEvent=class{static async requestPermission(){return ask}};
 const send=()=>{const e=new Event('deviceorientation');e.beta=beta;e.gamma=gamma;window.dispatchEvent(e)};setInterval(()=>sends&&send(),16);
 const mode=()=>JSON.stringify([G.save.stick,!!G.save.tilt])+' '+say.textContent;
 ask='denied';btn.disabled=false;document.querySelector('.ctl').click();btn.click();await zz(60);o.push('refused: '+mode());
 ask='granted';sends=false;btn.disabled=false;document.querySelector('.ctl').click();btn.click();await zz(1600);o.push('no sensor: '+mode());sends=true;
 btn.disabled=false;document.querySelector('.ctl').click();btn.click();await zz(300);o.push('allowed: '+mode());
 await G.begin(+l);const s=G.sim,P=G.pilot,dt=1/60;
 const run=(sec,each)=>{let hi=0,last=null,most=0;for(let n=0;n<sec*60;n++){each?.(n);send();G.state==='out'&&(G.state='play');G.W.hearts=3;G.frame(dt);const v=P.side?.off??0;if(last!==null)hi=Math.max(hi,Math.abs(v-last)/dt);last=v;most=Math.max(most,Math.abs(P.lane))}return{lane:+P.lane.toFixed(2),room:+P.room.toFixed(1),aside:hi.toFixed(1)+' m/s'}};
 o.push('straight '+JSON.stringify(run(1)),'speed '+Math.hypot(s.v[0],s.v[2]).toFixed(1));
 const at=s.along(12);for(const [name,B] of [['held at 45',45],['held upright',85],['nearly flat',12]]){
  s.p=[...at];s.p[1]+=.3;s.v=[0,0,0];s.st='air';s.seg=0;s.track();beta=B;gamma=0;document.querySelector('#res').click();run(.4);
  // a lean of 14 degrees to the right of a phone held at B: what its sensor says
  const set=(d)=>{const u=[-Math.sin(d*RAD),Math.sin(B*RAD)*Math.cos(d*RAD),Math.cos(B*RAD)*Math.cos(d*RAD)];beta=Math.atan2(u[1],Math.hypot(u[0],u[2]))/RAD;gamma=Math.atan2(-u[0],u[2])/RAD};
  set(14);const r=run(.7);set(-14);const q=run(.9);set(0);const z=run(.7);o.push(name+': right '+r.lane+' of '+r.room+', left '+q.lane+', back '+z.lane+', fastest aside '+r.aside)}
 // a hand that trembles by a degree and a half must not move the cat
 beta=45;gamma=0;document.querySelector('#res').click();run(.3);o.push('trembling '+JSON.stringify(run(1.5,n=>{gamma=Math.sin(n*.9)*1.5})));
 return o.join('\n')},process.argv[2]||'0'));await b.close()})()
