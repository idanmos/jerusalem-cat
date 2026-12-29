// Stands in for playwright in tools/*.js where no browser can be had: each page is a Node process (page.js). ROOT_<port>=folder picks another copy of the game
const {fork}=require('child_process'),path=require('path'),zz=n=>new Promise(r=>setTimeout(r,n));
class Page{constructor(o={}){const v=o.viewport||{width:1280,height:720};this.o={W:v.width,H:v.height,DPR:o.deviceScaleFactor||1,touch:o.hasTouch};this.h={};this.w=new Map;this.n=0;this.inits=[];this.start()}
 start(){this.c=fork(path.join(__dirname,'../page.js'),{stdio:['ignore','inherit','inherit','ipc'],execArgv:['--no-warnings','--experimental-vm-modules','--max-old-space-size=4000'],serialization:'advanced'});
  this.c.on('message',m=>{if(m.ev){const f=this.h[m.ev]||[];for(const q of f)m.ev==='response'?q({status:()=>m.status,url:()=>m.url}):q({message:m.msg,stack:m.msg});if(m.ev==='pageerror'&&!f.length)console.log('PAGE ERR',m.msg);return}const q=this.w.get(m.id);this.w.delete(m.id);q&&(m.e?q[1](Error(m.e)):q[0](m.r))});
  this.c.on('exit',k=>{for(const q of this.w.values())q[1](Error('page ended '+k))});this.keyboard={down:k=>this.ask('key',{t:'keydown',k}),up:k=>this.ask('key',{t:'keyup',k}),press:async k=>{await this.keyboard.down(k);await this.keyboard.up(k)}}}
 ask(d,o={}){const id=++this.n;return new Promise((y,n)=>{this.w.set(id,[y,n]);this.c.send({id,do:d,...o})})}
 on(e,f){(this.h[e]||=[]).push(f)}
 async addInitScript(f,a){this.inits.push(typeof f==='function'?`(${f})(${JSON.stringify(a)??''})`:f)}
 async reload(){const S=await this.evaluate(()=>JSON.stringify({...localStorage}));this.w.clear();this.c.removeAllListeners('exit');this.c.kill();this.start();this.inits.unshift(`if(!localStorage.length)for(const[k,v]of Object.entries(${S}))localStorage.setItem(k,v)`);return this.goto(this.url)}
 goto(url){this.url=url;const u=new URL(url);return this.ask('goto',{url,root:path.resolve(process.env['ROOT_'+u.port]||process.cwd()),opt:this.o,inits:this.inits})}
 evaluate(f,a){return this.ask('eval',{isFn:typeof f==='function',code:String(f),arg:a})}
 async waitForFunction(f,a,o={}){const e=Date.now()+(o.timeout||30000)*1.5;for(;;){if(await this.ask('eval',{isFn:typeof f==='function',code:String(f),arg:a,bool:true}))return;if(Date.now()>e)throw Error('timeout '+String(f).slice(0,80));await zz(80)}}
 waitForTimeout(n){return zz(n)} screenshot(o){return this.ask('shot',{path:path.resolve(o.path)})} async addStyleTag(){} click(s){return this.evaluate(s=>document.querySelector(s).click(),s)}
 async close(){this.c.kill()} title(){return this.evaluate(()=>document.title)} setDefaultTimeout(){}}
class Ctx{constructor(o){this.o=o;this.p=[]}async newPage(o){const p=new Page(o||this.o);this.p.push(p);return p}async newContext(o){const c=new Ctx(o);this.p.push(c);return c}async close(){for(const p of this.p)await p.close()}}
module.exports={chromium:{launch:async()=>new Ctx},devices:{}};
