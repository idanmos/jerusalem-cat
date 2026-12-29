// The song and the air of the city (written by sound/make.py), with bells, meows and the dove's coo made here.
let A,out,wet,music,mg,lp,ambG={},buf={},muted=false,started=false;
const NOTES=[0,2,4,7,9,12,14,16,19,21,24];
export function init(m){muted=m}
export function start(){
 if(started){A.resume();music.play().catch(()=>{});return}started=true;
 A=new (window.AudioContext||window.webkitAudioContext);out=A.createGain();out.gain.value=muted?0:1;out.connect(A.destination);
 const n=A.sampleRate*2.4|0,ir=A.createBuffer(2,n,A.sampleRate);for(let c=0;c<2;c++){const d=ir.getChannelData(c);for(let i=0;i<n;i++)d[i]=(Math.random()*2-1)*(1-i/n)**3}
 wet=A.createConvolver();wet.buffer=ir;const w=A.createGain();w.gain.value=.32;wet.connect(w).connect(out);
 music=new Audio('s/music.mp3');music.loop=true;lp=A.createBiquadFilter();lp.type='lowpass';lp.frequency.value=5200;mg=A.createGain();mg.gain.value=0;A.createMediaElementSource(music).connect(lp).connect(mg).connect(out);mg.gain.linearRampToValueAtTime(.23,A.currentTime+4);music.play().catch(()=>{});
 for(const k of['birds','wind'])fetch(`s/${k}.mp3`).then(r=>r.arrayBuffer()).then(b=>A.decodeAudioData(b)).then(b=>{const s=A.createBufferSource(),g=ambG[k]=A.createGain();g.gain.value=0;s.buffer=b;s.loop=true;s.connect(g).connect(out);s.start();if(want[k])g.gain.setTargetAtTime(want[k],A.currentTime,1.5)}).catch(()=>{});
}
const want={};
export function air(o){for(const k of['birds','wind']){want[k]=o[k]||0;ambG[k]?.gain.setTargetAtTime(want[k],A.currentTime,1.2)}}
// a streak opens the music up
let up=0;export function lift(k){if(!lp||Math.abs(k-up)<.04&&(k||!up))return;up=k;lp.frequency.setTargetAtTime(5200*3.2**k,A.currentTime,.25)}
export function mute(v){muted=v;if(out)out.gain.setTargetAtTime(v?0:1,A.currentTime,.05)}
export function pause(v){if(!A)return;if(v){A.suspend();music.pause()}else{A.resume();music.play().catch(()=>{})}}
function tone(type,f0,f1,len,at,v,dry=1){const o=A.createOscillator(),g=A.createGain(),t=A.currentTime+at;o.type=type;o.frequency.setValueAtTime(f0,t);o.frequency.exponentialRampToValueAtTime(f1,t+len);g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(v,t+.008);g.gain.exponentialRampToValueAtTime(.0004,t+len);o.connect(g);if(dry)g.connect(out);g.connect(wet);o.start(t);o.stop(t+len+.05)}
const go=f=>(...a)=>{if(A&&A.state==='running')f(...a)};
const hz=i=>523.25*2**(NOTES[Math.min(i,10)]/12);
export const bell=go((i=0,v=.09,at=0)=>{const f=hz(i);tone('sine',f,f,1.3,at,v);tone('sine',f*2.76,f*2.76,.6,at,v*.35);tone('sine',f*5.4,f*5.4,.25,at,v*.12)});
export const chord=go(()=>{[0,2,4,5,7,9,10].forEach((n,i)=>bell(n,.09,i*.13))});
export const jump=go(()=>tone('sine',300,620,.14,0,.05));
export const bounce=go(()=>{tone('sine',180,560,.28,0,.14);bell(5,.05,.05)});
export const land=go(v=>tone('sine',150,70,.1,0,Math.min(.1,v*.006)));
export const whoosh=go((v=.07)=>noise(.5,700,1900,v));
export const splash=go(()=>{noise(.6,1400,500,.16);tone('sine',500,180,.25,0,.06)});
export const coo=go((v=.05)=>{tone('sine',470,560,.35,0,v);tone('sine',560,430,.6,.42,v)});
export const clay=go(v=>{tone('sine',310,240,.16,0,v);tone('triangle',820,700,.07,0,v*.5);tone('sine',1460,1380,.12,0,v*.25)});
export const tok=go(v=>tone('sine',190,120,.07,0,v));
export const flutter=go(()=>{for(let i=0;i<9;i++)setTimeout(()=>noise(.05,900+i*60,500,.09*(1-i/11)),i*46)});
export const bark=go((v=.05)=>{for(const at of[0,.2]){tone('sawtooth',420,190,.11,at,v*.5);tone('square',300,150,.09,at,v*.3)}noise(.1,1500,700,v)});
export const scratch=go(()=>{noise(.09,1500,2700,.07);noise(.07,3400,2200,.035)});
export const purr=go(()=>{for(let i=0;i<26;i++)tone('triangle',64-(i>13?6:0),52,.034,i*.05,.055*Math.sin((i+.5)/26*Math.PI),0)});
export const crash=go(()=>{noise(.16,2600,700,.2);clay(.12);for(const t of[60,130,210])setTimeout(()=>clay(.05),t)});
export const click=go(()=>tone('sine',660,660,.09,0,.05));
export const shutter=go(()=>{noise(.06,3000,2500,.14);setTimeout(()=>noise(.07,2200,1800,.1),90)});
function noise(len,f0,f1,v){const n=A.sampleRate*len|0,b=A.createBuffer(1,n,A.sampleRate),d=b.getChannelData(0);for(let i=0;i<n;i++)d[i]=(Math.random()*2-1)*Math.sin(Math.PI*i/n);const s=A.createBufferSource(),q=A.createBiquadFilter(),g=A.createGain();s.buffer=b;q.type='bandpass';q.Q.value=1.2;q.frequency.setValueAtTime(f0,A.currentTime);q.frequency.linearRampToValueAtTime(f1,A.currentTime+len);g.gain.value=v;s.connect(q).connect(g).connect(out);s.start()}
export const meow=go((p=1,v=.1)=>{const t=A.currentTime,L=.42/Math.sqrt(p)+.1,o=A.createOscillator(),g=A.createGain();o.type='sawtooth';o.frequency.setValueAtTime(420*p,t);o.frequency.linearRampToValueAtTime(700*p,t+L*.35);o.frequency.linearRampToValueAtTime(470*p,t+L);
 g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(v,t+.06);g.gain.setValueAtTime(v,t+L*.6);g.gain.linearRampToValueAtTime(0,t+L);
 for(const[a,b,c,q]of[[500,1050,620,6],[1500,2300,1300,9]]){const f=A.createBiquadFilter();f.type='bandpass';f.Q.value=q;f.frequency.setValueAtTime(a*p**.4,t);f.frequency.linearRampToValueAtTime(b*p**.4,t+L*.4);f.frequency.linearRampToValueAtTime(c*p**.4,t+L);o.connect(f).connect(g)}g.connect(out);g.connect(wet);o.start(t);o.stop(t+L+.05)});
