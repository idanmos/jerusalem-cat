// node look.js level out x,y,z>x,y,z ... : pictures from chosen points of the map; y is above the ground
const {chromium}=require('playwright');(async()=>{const [,,l,out,...V]=process.argv,b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']}),p=await b.newPage({viewport:{width:720,height:480}});p.on('pageerror',e=>console.log('ERR',e.message));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,done:{0:{t:9,k:0}},taught:2,mute:true}))});await p.goto('http://localhost:8123/');await p.waitForFunction('window.__ready',null,{timeout:90000});
await p.evaluate(async l=>{window.__nodraw=1;await __game.begin(+l);const G=__game,s=G.sim;for(let i=0;i<5;i++)G.frame(.01)},l);
for(let i=0;i<V.length;i++){const [a,c]=V[i].split('>').map(q=>q.split(',').map(Number));await p.evaluate(([a,c])=>{const G=__game,L=G.sim.L,gr=L.ground,h=(q)=>(gr?gr.at(q[0],q[2]):0)+q[1],C=G.cam,base=C.constructor.prototype.lookAt;
 // stand the cat on the nearest point of the way, so that everything around is there
 let e=1e9,k=0;L.route.forEach((r,i)=>{const d=Math.hypot(r[0]-a[0],r[2]-a[2]);if(d<e){e=d;k=i}});const m=G.sim;m.seg=Math.max(0,k-1);m.s=L.S[k];m.p=[...L.route[k]];m.v=[0,0,0];
 C.lookAt=function(){this.position.set(a[0],h(a),a[2]);base.call(this,c[0],h(c),c[2])};window.__nodraw=0;G.frame(.0001);G.frame(.0001)},[a,c]);await p.waitForTimeout(700);await p.evaluate(()=>__game.frame(.0001));await p.screenshot({path:`shots/${out}${i}.png`})}await b.close()})()
