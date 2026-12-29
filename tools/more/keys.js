// cpup.js level s [draw] : self time by function
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch(),p=await b.newPage({viewport:{width:393,height:720}});p.on('pageerror',e=>console.log('ERR',e.message.slice(0,300)));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;window.__nodraw=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true}))});await p.goto('http://localhost:8123/');await p.waitForFunction('window.__ready');
console.log(await p.evaluate(async([l,at,draw])=>{const G=__game;await G.begin(+l);const s=G.sim,L=s.L;let i=L.S.findIndex(v=>v>+at);const q=L.route[i];s.p=[q[0],q[1]+.3,q[2]];s.v=[0,0,0];s.st='air';s.seg=i;s.track();for(let k=0;k<60;k++)G.frame(1/60);

 const M=(await import('./gfx.js')).M,names=new Map(Object.entries(M).map(([k,v])=>[v,k])),C={},seen=new Map;let N=0;
 G.W.g.parent.traverse(o=>{for(const m of [].concat(o.material||[])){const kind=(o.isInstancedMesh?'I'+(o.instanceColor?'c':''):o.isSkinnedMesh?'S':'M')+(o.geometry.attributes.uv?'':'-uv')+(o.geometry.attributes.color?'':'-col');if(!seen.has(m)){seen.set(m,new Set);const f=m.customProgramCacheKey;m.customProgramCacheKey=function(){if(N){const k=(names.get(m)||m.name||m.type)+' '+m.uuid.slice(0,4);C[k]=(C[k]||0)+1;}return f.call(m)};m.__n=(names.get(m)||m.type)+' '+m.uuid.slice(0,4)}seen.get(m).add(kind)}});
 window.__nodraw=0;const v=G.post.rt.viewport;v.z=v.w=1;for(let k=0;k<4;k++)G.frame(1/60);N=1;for(let k=0;k<8;k++)G.frame(1/60);
 return Object.entries(C).sort((a,b)=>b[1]-a[1]).map(([k,v])=>v/8+' '+k+' '+[...([...seen].find(([m])=>m.__n===k)||[0,[]])[1]].join(' ')).join('\n')},process.argv.slice(2)));await b.close()})()
