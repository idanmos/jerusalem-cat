// rounds.js levels times : the same places again and again: what stays behind in memory (geometries, textures, programs, heap)
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch(),p=await b.newPage({viewport:{width:360,height:640}});p.on('pageerror',e=>console.log('ERR',e.stack||e));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;window.__nodraw=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:0}},taught:2,mute:true,pace:2,level:5}))});await p.goto('http://localhost:8123/');await p.waitForFunction('window.__ready');
const L=(process.argv[2]||'7,4,12').split(',').map(Number);
for(let t=0;t<(+process.argv[3]||3);t++){for(const l of L){await p.evaluate(l=>{__game.toMap();__game.begin(l)},l);await p.waitForFunction(l=>__game.state==='play'&&__game.lev===l,l);await p.evaluate(()=>{const G=__game;window.__nodraw=0;G.frame(1/60);window.__nodraw=1;for(let i=0;i<30;i++)G.frame(1/60)})
 console.log(t,l,await p.evaluate(()=>{const i=__game.R.info,m=process.memoryUsage();return `geometries ${i.memory.geometries} textures ${i.memory.textures} programs ${i.programs.length} heap ${m.heapUsed>>20} buffers ${m.arrayBuffers>>20}`}))}}
await b.close()})()
