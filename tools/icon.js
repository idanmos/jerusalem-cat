// node icon.js : the album's picture of the water jug of Ein Karem, a clay jug with a handle, drawn with three.js
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']}),p=await b.newPage();p.on('pageerror',e=>console.log(e.message));await p.goto('http://localhost:8123/credits.txt');
const url=await p.evaluate(async()=>{const T=await import('/three.js');const R=new T.WebGLRenderer({alpha:true,antialias:true,preserveDrawingBuffer:true});R.setSize(480,480);R.toneMapping=T.ACESFilmicToneMapping;R.setClearColor(0,0);const s=new T.Scene,c=new T.PerspectiveCamera(28,1,.1,50);c.position.set(1.6,3.1,8.2);c.lookAt(0,1.62,0);
const clay=new T.MeshStandardMaterial({color:0xc0713f,roughness:.8,side:T.DoubleSide}),pale=new T.MeshStandardMaterial({color:0xecd6ae,roughness:.8}),V=(a)=>a.map(q=>new T.Vector2(...q));
const curve=new T.SplineCurve(V([[.55,0],[.75,.12],[1.18,.8],[1.25,1.35],[1,1.95],[.5,2.4],[.42,2.75],[.62,3.1]]));s.add(new T.Mesh(new T.LatheGeometry(curve.getPoints(60),64),clay));
const lip=new T.Mesh(new T.TorusGeometry(.62,.07,16,64),clay);lip.rotation.x=Math.PI/2;lip.position.y=3.1;s.add(lip);
const water=new T.Mesh(new T.CircleGeometry(.56,48),new T.MeshStandardMaterial({color:0x4fb4d8,roughness:.1,metalness:.1}));water.rotation.x=-Math.PI/2;water.position.y=2.98;s.add(water);
const h=new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3([[.5,2.85,0],[1.25,2.95,0],[1.55,2.3,0],[1.1,1.6,0]].map(q=>new T.Vector3(...q))),40,.11,16),clay);s.add(h);
for(const [y,r] of [[1.62,1.2],[1.42,1.26]]){const t=new T.Mesh(new T.TorusGeometry(r,.045,12,80),pale);t.rotation.x=Math.PI/2;t.position.y=y;s.add(t)}
const l=new T.DirectionalLight(0xfff0d8,4);l.position.set(-4,6,5);s.add(l,new T.HemisphereLight(0xcfe4ff,0xc89868,2));R.render(s,c);return R.domElement.toDataURL('image/png')});
require('fs').writeFileSync('/tmp/jug.png',Buffer.from(url.split(',')[1],'base64'));await b.close()})()
