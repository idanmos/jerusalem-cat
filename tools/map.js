// node map.js 0,4,... : the stage map on a phone with each of these places chosen
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const p=await b.newPage({viewport:{width:440,height:820}});p.on('pageerror',e=>console.log('ERR',e.message,e.stack.slice(0,300)));await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:3},1:{t:9,k:1}},taught:1,mute:true}))});
await p.goto('http://localhost:8123/index.html');await p.waitForFunction('window.__ready',null,{timeout:90000});
const sel=process.argv[2].split(',').map(Number);
for(const s of sel){const r=await p.evaluate(s=>{const G=__game;const t=performance.now();G.toMap.keep=s;G.toMap();document.querySelector('#wait').hidden=true;document.querySelector('#iris').style.display='none';G.R.info.autoReset=false;G.R.info.reset();G.frame(.05);return[document.querySelector('#mN').textContent,document.querySelector('#go').textContent,G.R.info.render.triangles,G.R.info.render.calls,Math.round(performance.now()-t)]},s);console.log(s,...r);await p.screenshot({path:`shots/map${s}.png`})}
await b.close()})()
