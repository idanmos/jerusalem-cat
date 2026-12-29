// One "page" of the bench: the game's own modules in Node, with jsdom for the page and headless-gl (WebGL2, SwiftShader) for the picture. Not a browser.
const fs=require('fs'),path=require('path'),url=require('url'),vm=require('vm');
const {JSDOM}=require('jsdom'),C=require('@napi-rs/canvas'),createGL=require('gl');
const send=m=>process.send&&process.send(m),g=globalThis;let root,opt={W:720,H:480,DPR:1},inits=[],dom,w,d,raf=[],rid=0,ready=false;
const err=e=>{const t=String(e&&e.stack||e);send({ev:'pageerror',msg:t.slice(0,900)})};
process.on('uncaughtException',err);process.on('unhandledRejection',err);
const def=(k,v)=>Object.defineProperty(g,k,{value:v,writable:true,configurable:true});
const find=u=>{const p=decodeURIComponent(String(u).replace(/^file:\/\/|^https?:\/\/[^/]+\//,'').replace(/^\.?\//,'').split(/[?#]/)[0])||'index.html',f=path.join(root,p);return fs.existsSync(f)?f:null};
function boot(U){
 const html=fs.readFileSync(path.join(root,'index.html'),'utf8');
 dom=new JSDOM(html.replace(/<script\b[^>]*>[\s\S]*?<\/script>/g,''),{url:U,pretendToBeVisual:false});w=dom.window;d=w.document;
 for(const [k,v] of Object.entries({window:g,self:g,top:g,parent:g,document:d}))def(k,v);
 for(const k of['Node','Element','HTMLElement','HTMLCanvasElement','HTMLImageElement','Event','CustomEvent','KeyboardEvent','MouseEvent','TouchEvent','UIEvent','MutationObserver','DOMParser','localStorage','location','history'])if(w[k]!==undefined)def(k,w[k]);
 def('getComputedStyle',w.getComputedStyle.bind(w));
 def('PointerEvent',class extends w.MouseEvent{constructor(t,o={}){super(t,o);this.pointerId=o.pointerId??1;this.pointerType=o.pointerType??'touch';this.isPrimary=o.isPrimary??true}});w.PointerEvent=g.PointerEvent;
 def('navigator',{userAgent:'bench',language:'he',languages:['he'],maxTouchPoints:opt.touch?5:0,hardwareConcurrency:8,getGamepads:()=>[],vibrate(){},share:undefined});
 Object.assign(g,{innerWidth:opt.W,innerHeight:opt.H,devicePixelRatio:opt.DPR,screen:{width:opt.W,height:opt.H,orientation:{addEventListener(){}}},visualViewport:undefined,focus(){},scrollTo(){},alert(){}});
 g.matchMedia=q=>({matches:/coarse|hover: ?none/.test(q)?!!opt.touch:false,media:q,addEventListener(){},removeEventListener(){}});
 for(const k of['addEventListener','removeEventListener','dispatchEvent'])g[k]=(...a)=>w[k](...a);
 g.ResizeObserver=class{observe(){}unobserve(){}disconnect(){}};g.IntersectionObserver=g.ResizeObserver;def('PerformanceObserver',class{observe(){}disconnect(){}});
 g.requestAnimationFrame=f=>{raf.push([++rid,f]);return rid};g.cancelAnimationFrame=i=>{raf=raf.filter(q=>q[0]!==i)};
 const loop=()=>{const L=raf;raf=[];const t=performance.now();for(const[,f]of L)try{f(t)}catch(e){err(e)}setTimeout(loop,16)};setTimeout(loop,16);
 Object.defineProperty(d,'fonts',{value:{ready:Promise.resolve(),load:async()=>[],add(){}}});Object.defineProperty(d,'hidden',{value:false,configurable:true});Object.defineProperty(d,'visibilityState',{value:'visible',configurable:true});
 for(const[k,v]of[['clientWidth',()=>opt.W],['clientHeight',()=>opt.H]])Object.defineProperty(w.HTMLElement.prototype,k,{get:v,configurable:true});
 w.HTMLElement.prototype.setPointerCapture=w.HTMLElement.prototype.releasePointerCapture=w.HTMLElement.prototype.scrollIntoView=()=>{};w.HTMLElement.prototype.animate=()=>({cancel(){},finished:Promise.resolve(),addEventListener(){}});
 Object.defineProperty(w.HTMLElement.prototype,'innerText',{configurable:true,get(){return this.textContent}});
 // canvases
 const P=w.HTMLCanvasElement.prototype,real=s=>s&&(s.__k||s.__img)||s;
 for(const k of['width','height'])Object.defineProperty(P,k,{configurable:true,get(){return this['_'+k]??(k==='width'?300:150)},set(v){this['_'+k]=v=Math.max(0,Math.floor(+v||0));if(this.__k)this.__k[k]=v;if(this.__gl)this.__gl.getExtension('STACKGL_resize_drawingbuffer').resize(this.width,this.height)}});
 P.getContext=function(t,a){if(/webgl/.test(t))return this.__gl||=glOf(this,a||{});if(!this.__k)this.__k=C.createCanvas(this.width||1,this.height||1);if(!this.__2d){const x=this.__2d=this.__k.getContext('2d'),di=x.drawImage.bind(x),cp=x.createPattern.bind(x);x.drawImage=(s,...q)=>{let r=real(s);if(s&&s.__gl)r=glPic(s);if(r&&r.width>0)di(r,...q)};x.createPattern=(s,r)=>cp(real(s),r)}return this.__2d};
 P.toDataURL=function(...a){return (this.__gl?glPic(this):this.__k||C.createCanvas(1,1)).toDataURL(...a)};P.toBlob=function(f){f(new Blob([]))};
 g.ImageData=C.ImageData;g.Path2D=C.Path2D;
 const isz=(i,im)=>{for(const[k,v]of[['width',im.width],['height',im.height],['naturalWidth',im.width],['naturalHeight',im.height]])Object.defineProperty(i,k,{value:v,configurable:true})};
 Object.defineProperty(w.HTMLImageElement.prototype,'src',{configurable:true,get(){return this.__s||''},set(v){this.__s=v;(async()=>{const b=/^data:/.test(v)?Buffer.from(v.slice(v.indexOf(',')+1),'base64'):fs.readFileSync(find(v)||(()=>{send({ev:'response',status:404,url:String(v)});throw Error('404 '+v)})());const im=await C.loadImage(b);this.__img=im;isz(this,im);this.__ok=1;this.dispatchEvent(new w.Event('load'))})().catch(()=>this.dispatchEvent(new w.Event('error')))}});
 Object.defineProperty(w.HTMLImageElement.prototype,'complete',{configurable:true,get(){return!!this.__ok}});w.HTMLImageElement.prototype.decode=function(){return new Promise((y,n)=>{if(this.__ok)return y();this.addEventListener('load',()=>y());this.addEventListener('error',()=>n(Error('image')))})};
 g.Image=function(){return d.createElement('img')};
 g.fetch=async u=>{const f=find(u);send({ev:'response',status:f?200:404,url:new URL(u,U).href});return f?new Response(fs.readFileSync(f)):new Response(null,{status:404})};
 // silence: anything asked of the sound answers with more of the same
 const hush=new Proxy(function(){},{get:(t,k)=>k==='then'?undefined:k===Symbol.toPrimitive?()=>0:k==='currentTime'||k==='length'||k==='value'||k==='duration'?0:k==='sampleRate'?44100:k==='state'?'running':k==='getChannelData'?()=>new Float32Array(44100):hush,set:()=>true,apply:()=>hush,construct:()=>hush});g.AudioContext=g.Audio=function(){return hush};
 for(const f of inits)vm.runInThisContext(f);
 for(const m of html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/g)){if(/src=/.test(m[1])){const s=/src="([^"]+)"/.exec(m[1])[1];import(url.pathToFileURL(path.join(root,s)).href).catch(err)}else vm.runInThisContext(m[2])}
}
function pix(s){if(!s||ArrayBuffer.isView(s)||typeof s!=='object')return null;let c=s.__gl?glPic(s):s.__k||s.__img||s;if(c.data&&!c.getContext)return{width:c.width,height:c.height,data:new Uint8Array(c.data.buffer,c.data.byteOffset,c.data.length)};if(!c.getContext){const k=C.createCanvas(c.width,c.height);k.getContext('2d').drawImage(c,0,0);c=k}const x=c.getContext('2d').getImageData(0,0,c.width,c.height);return{width:c.width,height:c.height,data:new Uint8Array(x.data.buffer,x.data.byteOffset,x.data.length)}}
function glOf(el,a){const gl=createGL(el.width||opt.W,el.height||opt.H,{antialias:false,preserveDrawingBuffer:true,alpha:false,depth:true,stencil:false},{contextType:'webgl2'});if(!gl)throw Error('no webgl2');gl.canvas=el;g.WebGL2RenderingContext=gl.constructor;gl.getContextAttributes=()=>({alpha:false,antialias:false});
 let flip=false;const ps=gl.pixelStorei.bind(gl),FY=0x9240,PM=0x9241,CS=0x9243;gl.pixelStorei=(k,v)=>{if(k===FY){flip=!!v;return}if(k===PM||k===CS)return;ps(k,v)};
 const conv=(p,fmt,type)=>{let D=p.data;if(flip){const r=p.width*4;const o=new Uint8Array(D.length);for(let y=0;y<p.height;y++)o.set(D.subarray(y*r,y*r+r),(p.height-1-y)*r);D=o}const n={[gl.RGBA]:4,[gl.RGB]:3,[gl.RG]:2,[gl.RED]:1}[fmt]||4;if(type!==gl.UNSIGNED_BYTE)throw Error('texture type '+type);if(n===4)return D;const b=new Uint8Array(p.width*p.height*n);for(let i=0,o=0;i<D.length;i+=4)for(let k=0;k<n;k++)b[o++]=D[i+k];return b};
 const al=f=>{ps(gl.UNPACK_ALIGNMENT,1);f();ps(gl.UNPACK_ALIGNMENT,4)};const flipArr=(b,W,H)=>b;
 const t2=gl.texImage2D.bind(gl),s2=gl.texSubImage2D.bind(gl);
 gl.texImage2D=(...a)=>{if(a.length===6){const p=pix(a[5]);return al(()=>t2(a[0],a[1],a[2],p.width,p.height,0,a[3],a[4],conv(p,a[3],a[4])))}const p=a.length===9&&pix(a[8]);if(p)return al(()=>t2(a[0],a[1],a[2],a[3],a[4],0,a[6],a[7],conv(p,a[6],a[7])));return t2(...a)};
 gl.texSubImage2D=(...a)=>{if(a.length===7){const p=pix(a[6]);return al(()=>s2(a[0],a[1],a[2],a[3],p.width,p.height,a[4],a[5],conv(p,a[4],a[5])))}const p=a.length===9&&pix(a[8]);if(p)return al(()=>s2(a[0],a[1],a[2],a[3],a[4],a[5],a[6],a[7],conv(p,a[6],a[7])));return s2(...a)};
 return gl}
function glPic(el){const gl=el.__gl,X=el.width,Y=el.height,b=new Uint8Array(X*Y*4),f=gl.getParameter(gl.FRAMEBUFFER_BINDING);gl.bindFramebuffer(gl.FRAMEBUFFER,null);gl.readPixels(0,0,X,Y,gl.RGBA,gl.UNSIGNED_BYTE,b);gl.bindFramebuffer(gl.FRAMEBUFFER,f);const c=C.createCanvas(X,Y),x=c.getContext('2d'),im=x.createImageData(X,Y);for(let y=0;y<Y;y++)im.data.set(b.subarray((Y-1-y)*X*4,(Y-y)*X*4),y*X*4);for(let i=3;i<im.data.length;i+=4)im.data[i]=255;x.putImageData(im,0,0);return c}
const fix=s=>s.replace(/import\((['"])\.\//g,(m,q)=>`import(${q}${url.pathToFileURL(root+'/').href}`);
const H={goto:m=>{root=m.root;opt=m.opt;inits=m.inits;boot(m.url)},
 eval:async m=>{const f=m.isFn?vm.runInThisContext('('+fix(m.code)+')',{importModuleDynamically:vm.constants.USE_MAIN_CONTEXT_DEFAULT_LOADER}):null;const r=m.isFn?await f(m.arg):await vm.runInThisContext(m.code);return m.bool?!!r:r},
 shot:m=>{const c=glPic(d.getElementById('c'));fs.writeFileSync(m.path,c.toBuffer(/jpe?g$/.test(m.path)?'image/jpeg':'image/png'))},
 key:m=>w.dispatchEvent(new w.KeyboardEvent(m.t,{code:m.k,key:m.k,bubbles:true}))};
process.on('message',async m=>{try{send({id:m.id,r:await H[m.do](m)})}catch(e){send({id:m.id,e:String(e&&e.stack||e).slice(0,1500)})}});
