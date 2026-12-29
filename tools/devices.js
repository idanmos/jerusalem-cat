// node devices.js [names] : every screen on phones and tablets, upright and sideways; tells what is cut off or lies on something else
const {chromium}=require('playwright');
const D={se:[375,667],android:[360,640],pixel:[412,840],max:[440,830],pixelL:[840,360],maxL:[956,384],smallL:[640,320],fold:[673,780],tab:[800,1200],tabL:[1280,720],ipad:[1024,1290],ipadL:[1366,940]};
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
for(const n of (process.argv[2]?process.argv[2].split(','):Object.keys(D))){const [w,h]=D[n],c=await b.newContext({viewport:{width:w,height:h},hasTouch:true,isMobile:true,deviceScaleFactor:1}),p=await c.newPage();p.on('pageerror',e=>console.log(n,'ERR',e.message));
await p.addInitScript(()=>{window.__stay=1;window.__hold=1;localStorage.setItem('goldroofs.1',JSON.stringify({v:3,ctl:2,done:{0:{t:9,k:1},3:{t:65,k:3}},taught:0,mute:true}))});
await p.goto('http://localhost:8123/index.html');await p.waitForTimeout(250);await p.screenshot({path:`shots/d-${n}-load.png`});
await p.waitForFunction('window.__ready',null,{timeout:90000});
const check=s=>p.evaluate(([s])=>{const seen=e=>{const r=e.getBoundingClientRect(),c=getComputedStyle(e);return r.width>3&&r.height>3&&c.visibility!=='hidden'&&!e.closest('[hidden]')&&(()=>{for(let q=e;q&&q!==document.body;q=q.parentElement)if(+getComputedStyle(q).opacity<.1)return false;return true})()};
 const out=[],L=[...document.querySelectorAll('button,.pill,.rib,.panel,h1,h2,#say,#lesson b,#flow div,img,input')].filter(e=>!e.closest('#pins')&&e.id!=='pcI'&&seen(e));const R=L.map(e=>e.getBoundingClientRect()),nm=e=>e.id||e.className||e.tagName;
 L.forEach((e,i)=>{const r=R[i];if(r.left<-1||r.top<-1||r.right>innerWidth+1||r.bottom>innerHeight+1)out.push('CUT '+nm(e)+' '+[r.left,r.top,r.right,r.bottom].map(Math.round));
  L.forEach((f,j)=>{if(j<=i||e.contains(f)||f.contains(e))return;const q=R[j],x=Math.min(r.right,q.right)-Math.max(r.left,q.left),y=Math.min(r.bottom,q.bottom)-Math.max(r.top,q.top);if(x>3&&y>3&&!(e.closest('.panel')&&e.closest('.panel')===f.closest('.panel')))out.push('OVER '+nm(e)+' / '+nm(f)+` ${x|0}x${y|0}`)});
  if(e.tagName==='BUTTON'&&(r.width<40||r.height<40))out.push('SMALL '+nm(e)+` ${r.width|0}x${r.height|0}`)});
 return s+': '+(out.join(' ; ')||'ok')},[s]);
const shot=async s=>{await p.evaluate(()=>{document.getAnimations().forEach(a=>{try{a.finish()}catch{a.pause()}})});await p.waitForTimeout(350);console.log(n,w+'x'+h,await check(s),Date.now()%1e6);await p.screenshot({path:`shots/d-${n}-${s}.png`})};
await p.evaluate(()=>{window.__nodraw=0;const G=__game;G.toMap();document.querySelector('#wait').hidden=true;document.querySelector('#iris').style.display='none';for(let i=0;i<12;i++)G.frame(.05)});await shot('map');
await p.evaluate(async()=>{window.__nodraw=1;const G=__game;await G.begin(10);for(let i=0;i<75;i++)G.frame(1/30);window.__nodraw=0;G.frame(.001)});await shot('play');
await p.evaluate(()=>document.querySelector('#bPause')?.click());await p.evaluate(()=>__game.frame(.001));await shot('pause');
await p.evaluate(()=>{const G=__game;document.querySelector('#res')?.click();G.photoMode();G.frame(.01)});await shot('photo');
await p.evaluate(()=>{__game.snap()});await shot('postcard');
await p.evaluate(()=>{__game.state='play';__game.finish();for(let i=0;i<90;i++)__game.frame(1/30)});await p.waitForTimeout(2600);await shot('end');
await p.evaluate(()=>{__game.toMap();__game.album();__game.frame(.01)});await shot('album');await c.close()}
await b.close()})()
