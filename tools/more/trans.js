const {chromium}=require('playwright');(async()=>{const b=await chromium.launch(),p=await b.newPage({viewport:{width:320,height:200}});p.on('pageerror',e=>console.log('ERR',e.message.slice(0,300)));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;window.__nodraw=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true,stick:true}))});await p.goto('http://localhost:8123/');await p.waitForFunction('window.__ready');
for(const l of process.argv[2].split(','))console.log(await p.evaluate(async l=>{const G=__game;await G.begin(+l);const L=G.sim.L,Q=L.plats.filter(q=>!['crate','dome'].includes(q.kind)&&!q.side&&!q.train);const out=[];
const e=(q,s)=>[q.x+s*q.hz*q.s,q.y+(q.slope||0)*s*q.hz,q.z+s*q.hz*q.c];
for(let i=1;i<Q.length;i++){const a=Q[i-1],b=Q[i],A=e(a,-1),B=e(b,1);const gap=Math.hypot(A[0]-B[0],A[2]-B[2]),dy=B[1]-A[1];const line=L.lines.some(n=>Math.hypot(n.a[0]-A[0],n.a[2]-A[2])<4);let t=(b.yaw-a.yaw)*57.3;out.push([a.kind,b.climb?'CLIMB':b.kind,gap.toFixed(1),dy.toFixed(1),t.toFixed(0)+'°',line?'line':''].join(' '))}
return l+' n='+Q.length+'\n'+out.join('\n')},l));await b.close()})()
