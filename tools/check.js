// node check.js url level,level... : opens each stage in a browser and reports errors
const {chromium}=require('playwright');const [,,url,levels]=process.argv;
(async()=>{const px=url.startsWith('https')&&process.env.HTTPS_PROXY,b=await chromium.launch({...(px&&{proxy:{server:px}}),args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const ctx=await b.newContext({viewport:{width:393,height:700}}),q=levels.split(',').map(Number);let bad=0;
const one=async l=>{const p=await ctx.newPage(),e=[];p.on('response',r=>r.status()>=400&&e.push(r.status()+' '+r.url()));p.on('pageerror',x=>e.push('ERR '+x.message));
try{await p.goto(url,{timeout:60000});await p.waitForFunction('window.__ready',null,{timeout:60000});await p.evaluate(l=>__game.begin(l),l);await p.waitForFunction(l=>__game.state==='play'&&__game.W?.L.lv===l,l,{timeout:60000});await p.waitForTimeout(1500)}catch(x){e.push('FAIL '+x.message.slice(0,200))}
bad+=e.length;console.log(l,e.join(' | ')||'clean');await p.close()};
await Promise.all([0,1,2].map(async()=>{while(q.length)await one(q.shift())}));await b.close();process.exit(bad?1:0)})()
