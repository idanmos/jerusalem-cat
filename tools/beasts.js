// node beasts.js : where the zoo's animals are, and a close picture of each kind
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']}),p=await b.newPage({viewport:{width:900,height:560}});p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>/error|warn/i.test(m.type())&&!/GL Driver/.test(m.text())&&console.log(m.text().slice(0,900)));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{},taught:2,mute:true}))});
await p.goto('http://localhost:8123/index.html');await p.waitForFunction('window.__ready',null,{timeout:90000});

await p.evaluate(()=>{window.__nodraw=1;return __game.begin(10)});
const want=(process.argv[2]||'flamingo,giraffe,zebra,rhino,gazelle,elephant,ark,lake').split(',');
for(const k of want){await p.evaluate(k=>{const G=__game,L=G.sim.L,s=G.sim,D=G.zoo||{};
 const spots={flamingo:[-3424,4318,16],giraffe:[-3481,4342,16],zebra:[-3592,4481,11],rhino:[-3666,4496,11],gazelle:[-3877,4449,14],elephant:[-4059,4466,22],ark:[-4150,4385,26],lake:[-3390,4215,70]};
 const [x,z,d]=spots[k];let i=0,bd=1e9;L.route.forEach((q,j)=>{const e=Math.hypot(q[0]-x,q[2]-z);if(e<bd){bd=e;i=j}});const q=L.route[i];
 G.W.hearts=3;s.p=[q[0],q[1]+.3,q[2]];s.v=[0,0,0];s.st='air';s.seg=i;s.track();G.state='play';window.__nodraw=1;for(let n=0;n<30;n++)G.frame(1/30);
 let cx=x,cz=z,cy=L.ground.at(x,z);const n=G.W.npc.all.filter(n=>n.yard&&Math.hypot(n.yard.x-x,n.yard.z-z)<2);if(n.length){cx=n[0].pos.x;cz=n[0].pos.z;cy=n[0].pos.y}
 if(k==='rhino'){const y=n[0].yaw+2.2;q[0]=cx-Math.sin(y)*9;q[2]=cz-Math.cos(y)*9}const l=Math.hypot(q[0]-cx,q[2]-cz)||1,D2=k==='flamingo'?6:k==='rhino'?4.5:d*.75,px=cx+(q[0]-cx)/l*D2,pz=cz+(q[2]-cz)/l*D2,c=G.cam,big=k==='ark'?5:k==='giraffe'?2.6:k==='elephant'?1.6:.9,up=k==='lake'?30:big+(k==='ark'?5:.8);
 const base=c.constructor.prototype.lookAt;c.lookAt=function(){this.position.set(px,cy+up,pz);base.call(this,cx,cy+big,cz)};window.__nodraw=0;G.frame(1/60);G.frame(1/60)},k);
 await p.waitForTimeout(900);await p.evaluate(()=>{__game.frame(1/60);__game.frame(1/60)});await p.screenshot({path:'shots/z-'+k+'.png'})}
await b.close()})()
