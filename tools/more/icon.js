const {createCanvas}=require('@napi-rs/canvas');const c=createCanvas(160,160),g=c.getContext('2d');
const gl=g.createRadialGradient(80,88,8,80,88,76);gl.addColorStop(0,'rgba(255,214,120,.95)');gl.addColorStop(1,'rgba(255,190,80,0)');g.fillStyle=gl;g.fillRect(0,0,160,160);
g.lineJoin=g.lineCap='round';g.strokeStyle='#4b2140';g.lineWidth=6;g.beginPath();g.arc(80,30,13,0,7);g.stroke();
g.fillStyle='#8a4b2a';g.beginPath();g.moveTo(50,58);g.lineTo(80,38);g.lineTo(110,58);g.closePath();g.fill();g.stroke();
const b=g.createLinearGradient(50,60,110,122);b.addColorStop(0,'#fff3b8');b.addColorStop(1,'#ffb02e');g.fillStyle=b;g.beginPath();g.moveTo(52,60);g.lineTo(108,60);g.lineTo(116,116);g.lineTo(44,116);g.closePath();g.fill();g.stroke();
g.lineWidth=4;for(const x of[68,92]){g.beginPath();g.moveTo(x,60);g.lineTo(x+(x-80)*.35,116);g.stroke()}
g.fillStyle='#ff7a2f';g.beginPath();g.moveTo(80,72);g.quadraticCurveTo(95,95,80,106);g.quadraticCurveTo(65,95,80,72);g.fill();g.fillStyle='#fff6c9';g.beginPath();g.ellipse(80,98,4,8,0,0,7);g.fill();
g.lineWidth=6;g.fillStyle='#8a4b2a';g.beginPath();g.roundRect(38,116,84,16,6);g.fill();g.stroke();
require('fs').writeFileSync('./ui/i_lamp.webp',c.toBuffer('image/webp',88));
