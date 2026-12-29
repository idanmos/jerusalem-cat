const {createCanvas}=require('@napi-rs/canvas'),fs=require('fs');const d=JSON.parse(fs.readFileSync('./g/c1.json'));
const line=a=>{const o=[];let x=0,z=0;for(let i=0;i<a.length;i+=2){x+=a[i];z+=a[i+1];o.push([x/10,z/10])}return o};
const [cx,cz,R]=process.argv.slice(2).map(Number),W=1000,k=W/2/R,c=createCanvas(W,W),g=c.getContext('2d');g.fillStyle='#fff';g.fillRect(0,0,W,W);const X=x=>(x-cx)*k+W/2,Z=z=>(z-cz)*k+W/2;
for(const [t,h,s,r] of d.b){const p=line(r);if(Math.hypot(p[0][0]-cx,p[0][1]-cz)>R*1.6)continue;g.beginPath();p.forEach((q,i)=>g[i?'lineTo':'moveTo'](X(q[0]),Z(q[1])));g.closePath();g.fillStyle=t===1?'#d98':h>120?'#888':'#cb9';g.fill();g.strokeStyle='#543';g.stroke();g.fillStyle='#000';g.font='10px sans';g.fillText((h/10).toFixed(0),X(p[0][0]),Z(p[0][1]))}
g.strokeStyle='#06c';g.lineWidth=2;for(const [n,a] of d.names){g.beginPath();for(let i=0;i<a.length;i+=2)g[i?'lineTo':'moveTo'](X(a[i]/10),Z(a[i+1]/10));g.stroke();g.fillStyle='#06c';g.fillText(n,X(a[0]/10),Z(a[1]/10))}
g.strokeStyle='#c00';g.beginPath();d.guide.forEach((q,i)=>g[i?'lineTo':'moveTo'](X(q[0]),Z(q[1])));g.stroke();
g.strokeStyle='#aaa';g.lineWidth=.5;for(let v=-R;v<=R;v+=20){g.beginPath();g.moveTo(X(cx+v),0);g.lineTo(X(cx+v),W);g.moveTo(0,Z(cz+v));g.lineTo(W,Z(cz+v));g.stroke();g.fillStyle='#090';g.fillText((cx+v).toFixed(0),X(cx+v),10);g.fillText((cz+v).toFixed(0),2,Z(cz+v))}
fs.writeFileSync('shots/map1.jpg',c.toBuffer('image/jpeg',85));
