// [DETAIL=0..5] node prof.js level s1,s2,.. : triangles and calls of every pass at places of the way, by kind of thing
const {chromium}=require('playwright');const [,,l,at]=process.argv;
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const p=await b.newPage({viewport:{width:393,height:720}});p.on('pageerror',e=>console.log('ERR',e.message));
await p.addInitScript(level=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0},1:{t:9,k:0},2:{t:9,k:0},3:{t:9,k:0}},taught:1,mute:true,pace:2,level}))},+(process.env.DETAIL||0));
await p.goto(`http://localhost:8123/index.html`);await p.waitForFunction('window.__ready',null,{timeout:90000});
await p.evaluate(async l=>{await __game.begin(+l);__game.R.info.autoReset=false},l);
for(const s of at.split(',').map(Number))console.log(l,s,await p.evaluate(async s=>{const G=__game,{sim,R,W}=G,M=(await import('./gfx.js')).M,names=new Map(Object.entries(M).map(([k,v])=>[v,k]));
 let i=0;while(i<sim.L.S.length-1&&sim.L.S[i]<s)i++;const q=sim.L.route[i];sim.p=[q[0],q[1]+.3,q[2]];sim.v=[0,0,0];sim.st='air';sim.seg=i;sim.track();window.__nodraw=1;for(let k=0;k<50;k++)G.frame(1/60);
 const J=performance.now();for(let k=0;k<60;k++)G.frame(1/60);const js=(performance.now()-J)/60;window.__nodraw=0;
 const T={},root=W.g.parent;const tri=o=>{const g=o.geometry,n=Math.min(g.drawRange.count,g.index?g.index.count:g.attributes.position?.count||0)/3;return n*(o.isInstancedMesh?o.count:1)};
 const up=o=>{const w=[];for(let q=o.parent;q&&q!==root;q=q.parent)w.push((q.name||q.constructor.name[0])+q.children.length);return w.slice(0,2).join('<')};const nm=o=>up(o)+' '+(o.userData.kind||'')+(o.isInstancedMesh?'I:':o.isSkinnedMesh?'S:':'')+((names.get(o.material)||names.get(Object.getPrototypeOf(o.material)))||o.material.name||o.material.type.slice(0,8))+(o.isInstancedMesh?'/'+Math.round(tri(o)/o.count):'');
 let pass='main';const add=(o,w)=>{const k=w+' '+nm(o);(T[k]||(T[k]=[0,0]))[0]+=tri(o);T[k][1]++;const t='= '+w;(T[t]||(T[t]=[0,0]))[0]+=tri(o);T[t][1]++};
 root.traverse(o=>{if(!o.isMesh&&!o.isPoints)return;const a=o.onBeforeRender;o.__a??=a;o.onBeforeRender=function(...x){const rt=R.getRenderTarget();add(o,rt===G.post.rt?'main':'water');o.__a.apply(o,x)};const q=o.onBeforeShadow;o.onBeforeShadow=()=>{q.call(o);add(o,'shadow')}});
 const I=R.info.render,all=[0,0];for(let k=0;k<12;k++){G.frame(1/60);all[0]+=I.calls/12;all[1]+=I.triangles/12e3}for(const k in T){T[k][0]/=12;T[k][1]/=12}
 return 's '+sim.s.toFixed(0)+' js '+js.toFixed(1)+'ms, all '+all[1].toFixed(0)+'k / '+all[0].toFixed(0)+'\n'+Object.entries(T).sort((a,b)=>b[1][0]-a[1][0]).slice(0,40).map(([k,v])=>`  ${k}  ${Math.round(v[0]/1000)}k / ${+v[1].toFixed(1)}`).join('\n')},s));
await b.close()})()
