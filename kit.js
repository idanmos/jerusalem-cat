/* Builders from the game "The Last House" (street.js), reused as they are: house, olive tree, city trees, market stall, jars, baskets and the carved doors and windows.
   face() below is the only new part: it gathers the faces so that this game can turn them into three.js geometry. */
export const KIT={upper:true,out:null};
const window={},isIOS=false,safeView=false,portable=false,iosLiteWorld=false;
function solid(){}function height(){return 0}
function face(a,b,c,d,col,tex=0,ao=1,normal=null){KIT.out.push([a,b,c,d,col,tex,ao,normal])}
export function collect(fn,s=1){KIT.out=[];seed=s*7919|0;detail=2;fn();const o=KIT.out;KIT.out=null;return o}
let PI=Math.PI;
let TAU=2*PI;
let {abs,cos,sin,sqrt,pow,atan2,hypot,floor,min,max,ceil,round}=Math;
let clamp=(v,a,b)=>max(a,min(b,v));
let mix=(a,b,t)=>a+(b-a)*t;
let seed=1981;
let range=(l,h)=>mix(l,h,rand());
let pick=a=>a[floor(rand()*a.length)];
let dynamic=null;
let mapped=[];
let detail=2;
let stone=0xe4c99f;
let ivory=0xf6dfb7;
let ochre=0xd6a770;
let wood=0x765037;
let umber=0x492d24;
let blue=0x17566b;
let wine=0x98383a;
let roadZ=-164.5;
let roadEast=gradeCurve([[125,-335],[137,-334.4],[159,-307],[177,-275],[196,-265],[229,-204],[248,-189],[267,-151],[288,-101],[313,-82],[330,-45],[338,-43],[355,-54],[379,-49],[408,-78],[431,-119],[455,-128],[480,-114],[501,-78],[526,-44],[543,-46],[559,-34],[589,31],[619,46],[641,41],[684,-5],[706,-12],[744,0],[798,17],[941,-64],[997,-74],[1038,-59],[1095,-6],[1141,9],[1183,-5],[1234,-65],[1293,-78],[1346,-42],[1408,11],[1476,26],[1534,13],[1572,8]]);
let pilgrimShift=gradeCurve([[-870,0],[-837,0],[-782,-5.96],[-728,-3.1],[-693,0],[-652,2.73],[-586,-1.52],[-547,-5.73],[-498,-5.24],[-432,1.92],[-390,3.67],[-350,0],[-320,0]]);
let pilgrimZ=x=>roadZ+pilgrimShift(x);
function rand(){seed=Math.imul(1664525,seed)+1013904223|0;return (seed>>>0)/4294967296}
function tone(c,k){return min(255,round((c>>16)*k))<<16|min(255,round((c>>8&255)*k))<<8|min(255,round((c&255)*k))}
function slab(x,y,z,w,d,col,tex=1,ao=1){
 let l=x-w/2,r=x+w/2,a=z-d/2,b=z+d/2;
 face([l,y,a],[l,y,b],[r,y,b],[r,y,a],col,tex,ao)
}
function box(x,y,z,w,h,d,col,tex=0,block=false,ao=.86){
 let l=x-w/2,r=x+w/2,a=z-d/2,b=z+d/2,t=y+h;
 let A=[l,y,a,ao],B=[r,y,a,ao],C=[r,y,b,ao],D=[l,y,b,ao],E=[l,t,a],F=[r,t,a],G=[r,t,b],H=[l,t,b];
 face(D,C,G,H,col,tex);face(B,A,E,F,col,tex);face(A,D,H,E,col,tex);face(C,B,F,G,col,tex);
 face(E,H,G,F,col,tex);if(!block||y>0)face(A,B,C,D,col,tex);
 if(block)solid(x,z,w,d,y,t)
}
function pillar(x,y,z,r,h,rt,col,tex=0,n=10,rz=1,phase=0,cap=true){
 let b=[],t=[];for(let i=0;i<n;i++){let a=phase+TAU*i/n;
 b.push([x+r*cos(a),y,z+rz*r*sin(a),.91]);t.push([x+rt*cos(a),y+h,z+rz*rt*sin(a)])}
 for(let i=0;i<n;i++){let j=(i+1)%n;
 face(b[j],b[i],t[i],t[j],col,tex);
 if(cap&&rt>0)face([x,y+h,z],t[j],t[i],null,col,tex)
 }
}
function beam(A,B,w,c,tex=0,n=6,end=w){
 let [x,y,z]=A,u=B[0]-x,v=B[1]-y,l=B[2]-z,L=hypot(u,v,l)||1;u/=L;v/=L;l/=L;
 let m=hypot(u,l),ex=m?l/m:1,ez=m?-u/m:0;
 let fx=v*ez,fy=l*ex-u*ez,fz=-v*ex;
 function pt(i,P,r){let a=TAU*i/n,s=sin(a)*r,k=cos(a)*r;return [P[0]+ex*k+fx*s,P[1]+fy*s,P[2]+ez*k+fz*s]}
 for(let i=0;i<n;i++)face(pt(i,A,w),pt(i+1,A,w),pt(i+1,B,end),pt(i,B,end),c,tex)
}
function rim(x,y,z,w,d,c=ivory){
 box(x,y,z,w+.38,.28,d+.38,c,4);
 box(x,y+.28,z,w+.21,.32,d+.21,stone,4);
 box(x,y+.6,z,w+.65,.2,d+.65,c,4)
}
function wareWheel(x,y,z,r,rows,n,phase,tex,turns,base=null){
 let previous;
 for(let k=0;k<rows.length;k++){
  const [h,w,c,shade=1]=rows[k],ring=[];
  for(let i=0;i<=n;i++){
   const a=phase+TAU*i/n,u=x+r*w*cos(a),v=z+r*w*sin(a);
   const Y=!k&&base?base(u,v):y+r*h;
   ring.push([u,Y,v,shade,i*turns/n,h*.75])
  }
  if(k)for(let i=0;i<n;i++)face(previous[i+1],previous[i],ring[i],ring[i+1],c,tex);
  previous=ring
 }
 const [h,,c]=rows[rows.length-1];
 for(let i=0;i<n;i++)face(previous[i+1],previous[i],[x,y+r*h,z,.28,.5,.5],null,tone(c,.46),0)
}
function wareLoop(x,y,z,r,a,c,course,n){
 const ca=cos(a),sa=sin(a);
 let last;
 for(let k=0;k<course.length;k++){
  const [w,h,size]=course[k],p=course[max(0,k-1)],q=course[min(k+1,course.length-1)];
  const dx=q[0]-p[0],dy=q[1]-p[1],L=hypot(dx,dy),ring=[];
  for(let i=0;i<=n;i++){
   const f=TAU*i/n,t=size*cos(f)/L,b=size*sin(f)*1.09,d=w+dy*t;
   ring.push([x+r*(ca*d-sa*b),y+r*(h-dx*t),z+r*(sa*d+ca*b),k===0?.65:1,i/n,k*.19])
  }
  if(last)for(let i=0;i<n;i++)face(last[i],ring[i],ring[i+1],last[i+1],c,26);
  last=ring
 }
}
function richLoop(x,z){return abs(x+60)<2&&z< -331&&z> -364?10:4}
function craftedPot(x,y,z,r,c=0xc06740){
 const old=detail;
 // Awnings sit on sloping streets. Follow the paving at the foot only.
 if(r===.43&&c===0xc06740)y=height(x,z);
 const ground=abs(height(x,z)-y)<.002;
 const a=sin(23.73*x+67.23*z+49*r),b=cos(x*9.79-z*52.17);
 const neck=.496+.082*a,shoulder=.895+.067*b,phase=b*.82;
 const trim=a<-.37?0x813d29:a>.44?0xe8b778:tone(c,.78);
 detail=old===1?1:2;
 wareWheel(x,y,z,r,[
  [0,.565,c,.51],[.12,.63,tone(c,.75),.89],[.54,.9,c,.93],
  [.93+.08*b,1,c],[1.255,shoulder,c,1.03],[1.49,.66+.065*a,c],
  [1.64,neck,c,.95],[1.79,neck-.018,trim,.84],
  [1.84,neck+.091,tone(c,.77)],[1.944,neck+.082,c,1.04],
  [1.96,neck-.094,tone(c,1.14),.94],[1.54,neck-.112,tone(c,.75),.32]
 ],abs(x+60)<2&&z< -331&&z> -364?32:11,phase,26,3,ground?(u,v)=>clamp(height(u,v)-.024,y-.19,y+.08*r):null);
 if(a<.35){
  detail=1;
  const loop=[[.82,1.23,.109],[1.011,1.43,.088],[.983,1.665,.082],[.79,1.764,.079],[neck-.028,1.716,.087]];
  wareLoop(x,y,z,r,phase,c,loop,richLoop(x,z));
  if(b<.15)wareLoop(x,y,z,r,phase+PI,c,loop,richLoop(x,z))
 }
 detail=old
}
function craftedAmphora(x,y,z,r,c=0xc06740){
 const old=detail,phase=.66*sin(12.7*x-14.52*z),v=cos(37.4*z+11.2*x);
 const line=v<-.3?tone(c,.64):v>.41?tone(c,1.24):tone(c,.82);
 const ground=abs(height(x,z)-y)<.002;
 detail=2;
 wareWheel(x,y,z,r,[
  [0,.395,c,.5],[.07,.512,tone(c,.78),.84],[.167,.523,c],
  [.213,.488,tone(c,.7)],[.74,.858+.035*v,c,.96],
  [1.085,.986,c],[1.255,1,c],[1.401,.973,line],
  [1.465,.954,c],[1.659,.832,c],[1.835,.542,c],[1.936,.414,c,.96],
  [2.293,.369,c,.83],[2.366,.396,line],[2.41,.488,tone(c,.8)],
  [2.508,.49,c,1.01],[2.55,.438,tone(c,1.11)],
  [2.54,.298,tone(c,1.19),.98],[2.15,.278,tone(c,.78),.27]
 ],16,phase,26,4,ground?(u,w)=>clamp(height(u,w)-.022,y-.083,y+.05*r):null);
 const handle=[[.89,1.48,.127],[1.026,1.661,.102],[1.061,1.891,.092],[.997,2.112,.09],
               [.86,2.229,.09],[.722,2.278,.087],[.529,2.27,.09],[.35,2.232,.105]];
 for(let angle of [phase,phase+PI])wareLoop(x,y,z,r,angle,c,handle,6);
 detail=old
}
function wareMarketClose(x){return x< -825||abs(x+693)<17||x> -270}
function marketBasket(x,y,z){
 const old=detail,rich=wareMarketClose(x),phase=cos(13.21*x+z)*PI;
 const fiber=phase<0?0xd29a5e:0xc68b43;
 const fruit=[0xc14423,0xc98d29,0x81944b,0x803643,0x988342][floor((1+sin(9.61*x+13*z))*2.49)];
 detail=2;
 const n=rich?14:8;
 let rim;
 for(let [h,w,col,ao] of [[0,.343,fiber,.54],[.157,.47,fiber],[.206,.478,0xf1c886],[.204,.428,0xad7138]]){
  const row=[];
  for(let i=0;i<=n;i++){
   const a=phase+TAU*i/n;
   row.push([x+w*cos(a),y+h,z+w*sin(a),ao??1,i*4/n,h*2.2])
  }
  if(rim)for(let i=0;i<n;i++)face(rim[i+1],rim[i],row[i],row[i+1],col,27);
  rim=row
 }
 for(let i=0;i<n;i++)face(rim[i+1],rim[i],[x,y+.231,z],null,tone(fruit,.63),0,.85);
 // Fruit half embedded in the filled tray. Offset each crown and vary the sizes.
 for(let k=0;k<7;k++){
  const a=phase+k*PI/3,d=k?.267:0,u=x+d*cos(a),v=z+d*sin(a);
  const h=y+(k?.242:.286),r=.132+.013*sin(a*3+x),c=tone(fruit,1+.139*cos(a*4+x));
  const m=rich?7:5;
  function point(i,t){
   const f=a+i*TAU/m;
   return [u+r*cos(f)*(t?.68:1),h+(t?.693:0)*r,v+r*sin(f)*(t?.68:1),t?1:.95]
  }
  for(let i=0;i<m;i++){
   face(point(i,0),point(i+1,0),[u,h-r*.83,v,.52],null,c);
   if(rich)face(point(i+1,0),point(i,0),point(i,1),point(i+1,1),c);
   face(point(i+1,rich),point(i,rich),[u+.014,h+r*.91,v,1.1],null,c)
  }
  if(rich){
   const p=[u+.014,h+r*.89,v],q=[u+.014+.125*cos(a),h+r*1.17,v+.125*sin(a)];
   face(p,[u+.06*cos(a)-.03*sin(a),h+r*1.23,v+.06*sin(a)+.03*cos(a)],q,
          [u+.06*cos(a)+.036*sin(a),h+r*1.04,v+.06*sin(a)-.036*cos(a)],0x587032,0,1,[0,.98,.2])
  }
 }
 detail=old
}
function marketWares(x,y,z,s,c){
 const old=detail,rich=wareMarketClose(x);
 detail=2;
 for(let t of [-1,1]){
  const h=y+(t===s?2.651:3.242),w=z+1.6*t;
  beam([x-3.2,h,w],[x+3.2,h,w],.067,0x784a2e,5,6);
  for(let side of [-1,1])beam([x+side*2.94,h-.57,w],[x+side*2.36,h,w],.063,0x986340,5,4)
 }
 // Runner with a contrasting woven selvedge, short folds and irregular hems.
 const parts=rich?32:10,cloth=sin(x*73+z)<0?0xe4c491:tone(c,1.24);
 const stripe=cloth===0xe4c491?c:0xe9c68f;
 let prev;
 for(let i=0;i<=parts;i++){
  const f=i/parts,u=x-2.935+5.87*f,fold=sin(41.73*f+x),end=.338+.055*cos(9*f+z)+.036*fold;
  const point=(d,h,ao)=>[u,y+h,z+s*d,ao,f*9,h*2];
  const pos=[point(-.75,.849,.82),point(.805,.85,1),point(.819+.012*fold,end+.147,.93),
             point(.821+.015*fold,end+.093,.96),point(.823+.016*fold,end+.032,.96),point(.824+.019*fold,end,.86)];
  if(i)for(let j=0;j<5;j++){
   face(prev[j],prev[j+1],pos[j+1],pos[j],j===2||j===4?stripe:cloth,21,
       j?1+.096*fold:1,j?[0,.04,s]:[0,1,0])
  }
  if(rich&&i&&i%2===1){
   const p=pos[5];
   beam(p,[u+.022*fold,p[1]-.105,p[2]],.011,stripe,21,4,.019)
  }
  prev=pos
 }
 detail=old
}
function gardenBerry(x,y,z,w,h,c){
 const q=[x,y+h,z,1.24],b=[x,y-h,z,.64];
 let p=[x+w,y,z];
 for(let i=1;i<=4;i++){
   let r=[x+cos(i*PI/2)*w,y,z+sin(i*PI/2)*w];
   face(p,q,r,null,c);face(r,b,p,null,c);p=r
 }
}
function cityTree(x,z,H=8,type=0){
 const saved=seed,lod=detail;
 seed=Math.imul(round(x*101),11939)^Math.imul(round(z*101),17627);
 const y=height(x,z)-.19,gate=abs(x+335)<15&&z>=85&&z<=115;
 const near=gate||abs(z-pilgrimZ(x))<14||abs(x+904)<32&&abs(z-roadZ)<41||z< -819&&x<25&&x> -380;
 const a0=range(0,TAU),lean=H*range(.011,.047),dx=lean*cos(a0),dz=lean*sin(a0);
 const radius=clamp(H*(type===0?.039:.036),.23,.36),bark=type===0?0x977557:0x785d45;
 solid(x,z,.69,.69,y,y+H);
 try{
  detail=0;
  // Gradually curve the bole above head height. Cylindrical UVs keep
  // the grain continuous across both the lit and shaded sides.
  const top=type===0?.731:type===1?.56:.502,N=near?12:9;
  const profile=type===0?[[0,1.43],[.056,1.13],[.17,1],[.41,.91],[.57,.88],[.666,1.01],[.715,1.38],[top,1.12]]:
    [[0,1.57],[.079,1.02],[.214,.89],[.31,.8],[top,.55]];
  function point(t,a,r){
   let k=(t/top)**2;
   return [x+dx*k+r*cos(a),y+H*t,z+dz*k+r*sin(a)]
  }
  let prev;
  for(let [t,w] of profile){
   let ring=[];
   for(let i=0;i<=N;i++){
    let a=a0+i*TAU/N,r=radius*w*(1+.045*cos(5*a+t*6)+.035*sin(3*a-t*4));
    ring.push([...point(t,a,r),t<.05?.48:t>top-.08?.78:1.04,i/N,(top-t)*H/1.28]);
    if(i&&prev)face(prev[i],prev[i-1],ring[i-1],ring[i],bark,28)
   }
   prev=ring
  }
  const X=x+dx,Z=z+dz,Y=y+top*H;
  if(type===0){
   // Old petiole bases form offset rows of projecting rhomboids.
   detail=2;
   for(let i=0;i<(near?17:8);i++){
    let t=.7-i*(near?.036:.064),r=radius*(t>.66?1.15:t>.57?.982:t<.2?1.01:.935);
    for(let j=0;j<7;j++){
     let a=a0+TAU*j/7+i*.43,base=point(t-.033,a,r*.9),p=point(t,a-.48,r*.96),q=point(t,a+.48,r*.96);
     let tip=point(t+.021,a,r*range(1.09,1.24)),c=pick([0xad8458,0x876043,0xbb9466,0x92704e]);
     base[3]=.49;tip[3]=1.17;
     face(base,p,tip,q,c,8,1,[cos(a)*.974,.21,sin(a)*.974]);
     if(i<4)face(tip,p,q,null,0x775134,8)
    }
   }
   const L=min(4.72,H*range(.422,.49)),count=gate?26:near?21:17;
   for(let k=0;k<count;k++){
    // Lower fronds sag well below the crown. At the heart, young
    // fronds rise nearly vertically and the pinnae cup upwards.
    let f=k/(count-1),a=a0+2.39996*k+range(-.076,.076),u=cos(a),v=sin(a);
    let length=L*range(.86,1.07),reach=length*(.69+.355*sin(PI*f)-.46*f*f);
    let rise=length*(-.437+1.25*f+range(-.052,.052)),arch=length*(.27-.157*f);
    let twist=range(-.14,.14)*length,off=(f-.54)*.5;
    let color=k<2?pick([0x96864b,0x9c894e,0x858147]):f>.78?pick([0x8eaa58,0xa8b562,0x769d4f]):
      pick([0x698844,0x567740,0x557748,0x7c9346,0x658550,0x497045]);
    function spine(t,s=0,down=0){
     let r=reach*t,b=twist*t*t+s;
     return [X+u*r-v*b,Y+off+rise*t+arch*4*t*(1-t)-down,Z+v*r+u*b,.71+.45*t]
    }
    detail=0;
    for(let i=0;i<5;i++){
     let t=i/5,b=t+.2,w=.049*(1-t)+.006,p=.049*(1-b)+.006;
     let c=i<1?0xb39955:tone(color,1.17);
     face(spine(t,-w),spine(t,w),spine(b,p),spine(b,-p),c,18,1,[u*.32,.94,v*.32]);
     face(spine(t,0,w),spine(t,0,-w),spine(b,0,-p),spine(b,0,p),c,18,1,[-v*.71,.69,u*.71])
    }
    let pairs=gate?21:near?17:13;
    for(let s of [-1,1]){
     let n=[.43*u-.3*s*v,.849,.43*v+.3*s*u];
     for(let j=0;j<pairs;j++){
      let t=.089+.846*(j+rand()*.4)/pairs,span=1-t;
      let size=length*range(.104,.166)*sin(PI*t)**.61;
      let advance=min(span,.15+.053*f+.027*rand()),b=advance*.5;
      let sag=size*(.81-.94*f+range(-.13,.17)),width=.217/pairs;
      let A=spine(t),B=spine(t+width*1.36),C=spine(t+b+width,s*size*.64,sag*.223-size*.125);
      let D=spine(t+b-width,s*size*.64,sag*.223-size*.125),E=spine(t+advance,s*size,sag);
      E[3]=1.18;A[3]=B[3]=.77+.21*f;
      let col=tone(color,range(.84,1.19)*(s>0?1:.907));
      detail=j%2?3:0;
      face(A,B,C,D,col,18,1,n);
      face(D,C,E,null,col,18,1,n)
     }
    }
   }
   // Curved stalks carry individual amber and russet dates in hanging strands.
   detail=2;
   for(let j=0;j<(gate?4:near?3:2);j++){
    let a=a0+j*2.4,u=cos(a),v=sin(a),len=range(.71,1.06),U=X+u*len,V=Z+v*len;
    let B=[X+.69*len*u,Y-.08,Z+.69*len*v],C=[U,Y-.51,V];
    beam([X,Y-.24,Z],B,.041,0xbd8d3d,8,4,.032);
    beam(B,C,.033,0xb88432,8,4,.019);
    let tint=pick([0xcc6c28,0xd69128,0x9e4920,0xbc6321]);
    for(let s=0;s<(near?5:3);s++){
     let f=s*2.4,dy=range(.29,.59),r=range(.088,.18),E=[U+cos(f)*r,C[1]-dy,V+sin(f)*r];
     beam(C,E,.018,0xa16c2a,8,3,.008);
     for(let i=0;i<(gate?6:near?4:3);i++){
      let t=(i+1)/(gate?6:near?4:3);
      gardenBerry(mix(U,E[0],t)+range(-.033,.033),C[1]-dy*t,mix(V,E[2],t)+range(-.032,.032),range(.036,.053),.071,tone(tint,range(.72,1.32)))
     }
    }
   }
  }else if(type===1){
   // Italian cypress. The outline is barrel-shaped with a short tip.
   // Offset whorls of upright sprays break up the silhouette.
   const R=H*range(.084,.116),low=range(.171,.226),c=pick([0x435c38,0x38573c,0x435c36,0x375539]);
   function center(t){return [x+dx*(.46+t),y+H*mix(low,1.015,t),z+dz*(.46+t)]}
   function wide(t){return R*(.13+.87*(1-t**2.84)**.72)*(.59+.41*min(1,sqrt(t*7)))}
   let last;
   for(let i=0;i<=10;i++){
    let t=i/10,[U,V,W]=center(t),ring=[];
    for(let j=0;j<9;j++){
     let a=a0+j*TAU/9+i*.274,r=wide(t)*range(.68,.89);
     ring.push([U+r*cos(a),V+range(-.027,.027)*H,W+r*sin(a),.71+.28*t])
    }
    if(last)for(let j=0;j<9;j++){
     let k=(j+1)%9;
     face(last[k],last[j],ring[j],ring[k],tone(c,range(.77,1.14)),8)
    }
    last=ring
   }
   let count=gate?178:near?125:84;
   for(let j=0;j<count;j++){
    let t=.97*(j+.5)/count,a=a0+j*2.4,r=wide(t),[U,V,W]=center(t);
    let h=min(range(.134,.239),1.13-t)*H,w=range(.39,.75)*r,lean=range(-.18,.18);
    let tint=tone(c,range(1.09,1.63)+.217*t),u=cos(a),v=sin(a);
    detail=j%3===0?0:3;
    for(let s of [-1,1]){
     function p(k,l){
      let d=r*(.72+.31*l)+k*s*.27*w,b=w*(k*.82+lean*l);
      return [U+u*d-v*b,V+h*(l-.42)+k*.09*w,W+v*d+u*b,l?1.2:.49,.5+.5*k,1-l]
     }
     face(p(-1,0),p(1,0),p(1,1),p(-1,1),tint,24,1,[u*.8,.6,v*.8])
    }
   }
  }else{
   // Broad shade trees fork below the leaf canopy.
   for(let j=0;j<9;j++){
    let f=a0+2.4*j,r=H*(j===8?.045:range(.135,.288)),u=cos(f),v=sin(f);
    let b=[x+dx*.68+u*r*.58,y+H*range(.393,.538),z+dz*.68+v*r*.58];
    let U=X+r*u,W=Z+r*v,V=y+H*(j===8?.85:range(.585,.773)),d=H*range(.139,.21);
    let c=pick([0x62833f,0x768b44,0x648241,0x4f763e,0x728948]);
    detail=0;
    beam([x+dx*.39,y+H*.31,z+dz*.39],b,.153,bark,28,5,.097);
    beam(b,[U,V,W],.098,bark,28,5,.036);
    let ring=Array.from({length:7},(_,i)=>{
      let a=f+i*TAU/7;
      return [U+d*cos(a)*range(.61,.91),V+d*range(-.19,.21),W+d*sin(a)*range(.61,.91)]
    });
    for(let k=0;k<7;k++){
     let A=ring[k],B=ring[(k+1)%7];
     face(A,[U,V+d*.76,W],B,null,c,8);
     face(B,[U,V-d*.63,W,.47],A,null,tone(c,.79),8)
    }
    for(let k=0;k<(near?21:14);k++){
     let a=k*2.4+f,p=range(-.68,.97),r=d*sqrt(1-p*p)*.79,l=range(.76,1.25)*d;
     let b=a+range(-1.02,1.02),u=cos(b),v=sin(b);
     function pt(i,j){
      let m=(j-.38)*l;
      return [U+cos(a)*r+i*v*l+.59*m*u,V+d*p+m*1.2+i*.21*l,W+sin(a)*r-i*u*l+.59*m*v,j?1.22:.59,.5+.5*i,1-j]
     }
     detail=k<7?0:3;
     face(pt(-1,0),pt(1,0),pt(1,1),pt(-1,1),tone(c,range(.87,1.37)+p*.18),24,1,[.63*cos(a),.77,.63*sin(a)])
    }
   }
  }
 }finally{seed=saved;detail=lod}
}
function heritageOlive(x,z,h){
 const saved=seed,lod=detail;
 seed=round(x*173+z*11217)|0;
 const y=height(x,z),r=h*range(.064,.102),a=range(0,6.28),near=abs(x-roadEast(z))<36;
 const first=[h*range(.176,.36),h*range(.57,.846),h*range(.33,.508)];
 solid(x,z,r*1.88,r*1.88);
 try{
  const bark=pick([0x796244,0x806b53,0x72614b,0x80654b]),n=near?15:9;
  const leaf=pick([0x74845d,0x708360,0x758855,0x637851,0x6e8054,0x798856]);
  const start=[x,y+.298*h,z],lines=near?7:4;
  // Folds in the trunk split at the base into broad, shallow buttress roots.
  // The troughs in the grain have darker occlusion than the ridges.
  function wood(i,t){
   let f=TAU*i/n,g=f+.98*t;
   let groove=cos(6*f+t*1.57+a)*.176+cos(3*f+a)*.134;
   let R=r*(1.73-.876*sqrt(t))*(.98+groove);
   let l=.62*r*sin(a)*sin(PI*t),m=.47*r*cos(a)*sin(PI*t);
   return [x+l+R*cos(g),y-.39+(h*.366+.39)*t+.31*r*sin(a+3*f)*t**3,z+m+R*sin(g),
      (.98+.72*groove)*(.52+.48*min(1,t*3)),i/n*1.8,t*h*.323]
  }
  detail=0;
  let prev;
  for(let j=0;j<=lines;j++){
   let ring=[];
   for(let i=0;i<=n;i++){
    ring.push(wood(i,j/lines));
    if(i&&prev)face(prev[i],prev[i-1],ring[i-1],ring[i],bark,28)
   }
   prev=ring
  }
  if(near){
   detail=2;
   for(let j=0;j<n;j++){
    let edge=P=>[mix(x,P[0],.54),P[1]-.031,mix(z,P[2],.54),.78];
    let A=prev[j],B=prev[j+1],C=edge(A),D=edge(B);
    face(A,C,D,B,0x957a59,28,1,[0,1,0]);
    face(C,D,[x,y+.22*h,z,.16],null,0x36281f,28)
   }
   for(let j=0;j<7;j++){
    let f=a+2.4*j,u=cos(f),v=sin(f),R=r*range(2.21,3.67),w=.37*r;
    let P=wood(round((f-.46)*n/TAU),.45);
    let M=[x+1.47*r*u,y+.23*r,z+1.47*r*v];
    let U=x+u*R-.37*v*r,W=z+v*R+.37*u*r;
    M[1]=max(M[1],height(M[0],M[2])+.055);
    beam(P,M,w,bark,28,4,w*.82);
    beam(M,[U,height(U,W)-.046,W],w*.83,bark,28,4,.033)
   }
  }
  // Low forks, old cut limbs, and younger ascending shoots.
  for(let j=0;j<(near?7:5);j++){
   let f=a+2.4*j,u=cos(f),v=sin(f);
   let [R,H,K]=j?[h*range(.213,.414),h*range(.558,.84),h*range(.297,.503)]:first;
   if(j===4){R*=.43;H=.896*h}
   let E=[x+u*R*.59,y+K,z+v*R*.59],Q=[x+u*R,y+H,z+v*R];
   let k=r*range(.45,.665),c=tone(bark,range(.79,1.17));
   detail=0;
   beam(start,E,k,c,28,near?6:4,k*.71);
   if(near){
    let bow=range(-.49,.49)*R;
    let bend=[mix(E[0],Q[0],.45)-v*bow,y+mix(K,H,.58),mix(E[2],Q[2],.45)+u*bow];
    beam(E,bend,k*.76,bark,28,6,k*.53);
    beam(bend,Q,k*.55,c,28,5,k*.2);
    detail=2;
    let spur=[bend[0]+u*.095*h,bend[1]+h*.132,bend[2]+v*.095*h];
    beam(bend,spur,k*.36,c,28,4,k*.104);
    if(j%3===0){
     let stump=[E[0]+v*r*.97,E[1]+k*1.19,E[2]-u*r*.97];
     beam(E,stump,k*.59,c,28,6,k*.424);
     beam(stump,[stump[0]+.017*v,stump[1]+.021,stump[2]-.017*u],k*.425,0xc19a67,8,6,.004)
    }
   }else beam(E,Q,k*.71,c,28,4,k*.21);
   // A small irregular shadow core. Most of the silhouette is overlapping
   // leafy sprays rather than a continuous faceted surface.
   let d=h*range(.165,.204),col=tone(leaf,range(.83,1.19)),[X,Y,Z]=Q;
   detail=0;
   let ring=[];
   for(let m=0;m<6;m++){
    let g=f+m*TAU/6,l=range(.47,.74)*d;
    ring.push([X+cos(g)*l,Y+range(-.17,.16)*d,Z+sin(g)*l,.79])
   }
   for(let i=0;i<6;i++){
    let p=ring[i],q=ring[(i+1)%6];
    face(p,[X,Y+d*.55,Z],q,null,col,8);
    face(q,[X,Y-d*.54,Z,.49],p,null,tone(col,.75),8)
   }
   for(let i=0;i<(near?19:10);i++){
    let g=f+i*2.4,U=cos(g),V=sin(g),alt=range(-.42,.72);
    let w=d*range(.61,1.015)*sqrt(1-alt*alt),mx=X+U*w,my=Y+d*alt,mz=Z+V*w;
    let tilt=range(-.81,.81),dir=g+tilt,dx=cos(dir),dz=sin(dir);
    let span=range(.68,1.11)*d,depth=range(.879,1.32)*d,fold=range(.045,.3);
    if(near&&i<8){
     detail=2;
     beam([X,Y-.16*d,Z],[mx,my,mz],.035,c,28,3,.012)
    }
    detail=i<9?0:3;
    function tuft(s,t){
     let l=(t-.427)*depth;
     return [mx-s*dz*span+dx*l*.58,my+l+s*d*.27-abs(s)*fold*d,mz+s*dx*span+dz*l*.58,
             .77+.45*t+.09*alt,.5+.5*s,1-t]
    }
    let shade=tone(col,range(.91,1.25)+.18*alt);
    if(near&&i<10){
     for(let s of [-1,1]){
      face(tuft(0,0),tuft(s,0),tuft(s,1),tuft(0,1),shade,24,1,[.56*U-.33*s*V,.76,.56*V+.33*s*U])
     }
    }else face(tuft(-1,0),tuft(1,0),tuft(1,1),tuft(-1,1),shade,24,1,[.55*U,.83,.55*V])
    if(near&&i<2){
     detail=1;
     let tip=[mx+.41*d*U,my-.46*d,mz+.41*d*V];
     beam([mx,my,mz],tip,.016,bark,28,3,.004);
     for(let l=0;l<11;l++){
      let t=.1+l*.089,G=g+l*2.4,du=cos(G),dv=sin(G),w=range(.094,.164);
      let p=[mix(mx,tip[0],t),mix(my,tip[1],t),mix(mz,tip[2],t)];
      function blade(q,b){return [p[0]+du*w*q+b*dv,p[1]+w*q*(.87-t),p[2]+dv*w*q-b*du]}
      face(p,blade(.46,.021),blade(1,0),blade(.46,-.021),l%3?0x80925e:0xb2b99a,18,1,[du*.5,.86,dv*.5])
     }
    }
   }
  }
 }finally{
  detail=lod;seed=saved;
  for(let k=0;k<190;k++)rand()
 }
}
function joineryPlane(x,y,z,s,sideways=false){
 const pt=(u,v,r)=>sideways?[x+s*r,y+v,z-s*u]:[x+s*u,y+v,z+s*r];
 function block(u,v,r,w,h,d,c,t=4){
   box(...pt(u,v,r),sideways?d:w,h,sideways?w:d,c,t)
 }
 function panel(u,v,r,w,h,c,t=4){
   face(pt(u-w/2,v,r),pt(u+w/2,v,r),pt(u+w/2,v+h,r),pt(u-w/2,v+h,r),c,t)
 }
 // A chamfered face with four returns. The rear disappears into its backing.
 function dress(u,v,r,w,h,d,c,t=4,b=.024){
   const rect=(q,a)=>{
     let out=[];
     for(let [i,j] of [[0,0],[1,0],[1,1],[0,1]]){
       let P=pt(u+(i-.5)*(w-2*a),v+a+j*(h-2*a),q);
       P[3]=j?1:.81;
       if(t===5){
         const off=(floor(abs(u*91+v*13))%8)*.125+.008;
         P[4]=off+.109*(w>h?j:i);P[5]=(w>h?u+i*w:v+j*h)*.48;
       }
       out.push(P)
     }
     return out
   };
   const A=rect(r,0),B=rect(r+d,b);
   for(let i=0;i<4;i++){
     let j=(i+1)%4;
     face(A[i],A[j],B[j],B[i],tone(c,.82),t)
   }
   face(...B,c,t)
 }
 function pin(u,v,r,R,c=0xc09457,n=5){
   let peak=pt(u,v,r+R*.55);
   const edge=k=>pt(u+R*cos(TAU*k/n),v+R*sin(TAU*k/n),r);
   for(let i=0;i<n;i++)face(edge(i),edge(i+1),peak,null,c,29)
 }
 function pull(u,v,r,R){
   const metal=0xb38a54;
   dress(u,v-.69*R,r,1.2*R,1.57*R,.021,0x65513a,29,.013);
   pin(u,v,r+.02,.47*R,metal,8);
   const ring=i=>pt(u+R*sin(i*TAU/10),v+R*(cos(i*TAU/10)-1),r+.031+R*.22*(1-cos(i*TAU/10)));
   for(let i=0;i<10;i++)beam(ring(i),ring(i+1),.17*R,metal,29,4)
 }
 function door(raised){
   const c=pick([0x865336,0x774932,0x916040,0x765242,0x66503c]),n=pick([6,7,8]);
   const r=raised?.135:.018,head=2.41;
   // About one door in three stands open onto its room. The leaves stay (the vertex order and the baked light keep
   // their match); the 3D view lays a room seen in depth over them. Chosen by place, so the random stream is untouched.
   if(!raised&&!dynamic){const o=pt(0,0,r+.05),q=pt(1,0,r+.05),k=pt(0,0,r+1.05);
    {const hh=sin(o[0]*12.9898+o[2]*78.233)*43758.5453;if(hh-Math.floor(hh)<.36)(window.__doorways||(window.__doorways=[])).push([o[0],o[1],o[2],q[0]-o[0],q[2]-o[2],k[0]-o[0],k[2]-o[2],1.46,head])}}
   panel(0,-.19,r,1.51,head+.2,0x37241b,5);
   for(let i=0;i<n;i++){
     let w=1.46/n;
     dress((i+.5-n*.5)*w,.095,r,w-.006,head-.101,range(.022,.032),tone(c,range(.87,1.15)),5,.009)
   }
   for(let j of [-1,1]){
     dress(j*.82,-.24,.006,.206,2.66,.176,stone,4,.024);
     dress(j*.83,-.23,.016,.309,.59,.197,ivory);
     dress(j*.815,2.237,.032,.288,.168,.18,ivory)
   }
   block(0,-.23,.132,1.74,.349,.289,stone);
   dress(0,2.413,raised?.212:.007,2.11,.348,raised?.063:.262,ivory,4,.041);
   let bars=rand()<.39?[.34,1.1,2.04]:[.32,2.008];
   for(let h of bars){
     dress(0,h,r+.023,1.425,.151,.068,tone(c,.78),5,.012);
     for(let u of [-.578,0,.578])pin(u,h+.081,r+.09,.028)
   }
   if(rand()<.5)pull(pick([-.46,.46]),1.41,r+.034,.08);
   else{
     dress(.458,1.229,r+.027,.457,.088,.065,0x4f3e2f,29,.008);
     for(let u of [.35,.551])dress(u,1.175,r+.084,.051,.184,.032,0xa67743,29,.008)
   }
 }
 function windowAt(u,v,w,h,dim){
   const r=dim?.074:.116,open=rand()>.38;
   const c=pick([0x866045,0x845638,0x617064,0x725240,0x805835,0x585548]);
   dress(u,v+h-.006,.008,w+.39,.178,.187,stone);
   if(dim)block(u,v-.126,.069,w+.421,.143,.359,ivory);
   for(let sign of [-1,1]){
     dress(u+sign*(w/2+.044),v,r-.041,.118,h,.122,ivory,4,.015);
     let a=u+sign*w*(open?.773:.256);
     if(open){
       // Each shutter opens a different amount on its vertical pivot.
       let L=u+sign*w*.51,D=range(.086,.283),W=w*.49;
       const edge=(t,b,q=0)=>pt(L+sign*W*t,v+b,r+.045+D*t+q);
       let A=edge(0,.028),B=edge(1,.028),C=edge(1,h-.021),E=edge(0,h-.021);
       face(...(sign>0?[A,B,C,E]:[B,A,E,C]),c,5);
       face(C,B,edge(1,.028,-.046),edge(1,h-.021,-.046),tone(c,.74),5);
       for(let b of [.157,h-.232]){
         const p=(t,a)=>edge(t,b+a,.017);
         face(...(sign>0?[p(0,0),p(.97,0),p(.97,.072),p(0,.072)]:[p(.97,0),p(0,0),p(0,.072),p(.97,.072)]),tone(c,.7),5)
       }
     }else{
       dress(a,v+.026,r+.01,w*.486,h-.043,.055,c,5,.011);
       for(let b of [.141,h-.227])panel(a,v+b,r+.073,w*.467,.074,tone(c,.63),5)
     }
   }
   if(open&&rand()<.45)for(let i of [-1,0,1])block(u+i*w*.25,v+.018,r+.022,.039,h-.013,.038,wood,5)
 }
 function roof(W,H){
   let u=pick([-1,1])*(W/2-.76);
   // Projecting limestone rain channel discharging clear of the masonry.
   block(u,H+.047,.491,.34,.092,.767,stone);
   for(let j of [-1,1])block(u+j*.141,H+.137,.496,.062,.118,.758,ivory);
   panel(u,H+.138,.201,.213,.127,0x534438);
   if(rand()<.56){
     const span=W-.61,n=ceil(span/1.62);
     for(let i=0;i<=n;i++)block(span*(i/n-.5),H+.34,-.133,.113,.805,.112,wood,5);
     for(let b of [.61,1.016])block(0,H+b,-.081,span+.3,.092,.097,0x8c6646,5)
   }else{
     block(0,H+.34,-.123,W,.51,.408,stone,2);
     block(0,H+.848,-.123,W+.098,.113,.454,ivory)
   }
 }
 function shade(){
   let dye=pick([0xb06140,0x74775a,0x576975,0xc88c4d,0xbd7552]);
   // A shallow woven shade with a catenary hem, suspended on wall brackets.
   function cloth(i,t,b=0){
     let f=i/12;
     return pt((f-.5)*3.34,3.29-.51*t-.123*sin(PI*f)-.109*sin(PI*t)-b,.018+1.64*t)
   }
   for(let i=0;i<12;i++){
     let c=(i===1||i===10)?ivory:dye;
     for(let j=0;j<3;j++)face(cloth(i,j/3),cloth(i,(j+1)/3),cloth(i+1,(j+1)/3),cloth(i+1,j/3),c,6);
     face(cloth(i,1,.158),cloth(i+1,1,.158),cloth(i+1,1),cloth(i,1),c,6)
   }
   for(let j of [-1,1]){
     let a=j*1.59;
     beam(pt(a,3.23,0),pt(a,2.734,1.694),.053,wood,5,5);
     beam(pt(a,2.349,0),pt(a,2.858,1.212),.047,wood,5,5)
   }
 }
 return {pt,block,panel,dress,pin,pull,door,windowAt,roof,shade}
}
function finishHouse(x,z,w,d,h){
 const pilgrim=x< -320&&d===9&&abs(abs(z-pilgrimZ(x))-12.76)<.01;
 const upper=abs(abs(x+55)-13.4)<.01&&w===13.4;
 if(!pilgrim&&!upper)return;
 const saved=seed,previous=detail;
 seed=Math.imul(round(137*x),17389)^Math.imul(round(91*z),6971);
 detail=2;
 const s=pilgrim?(z<pilgrimZ(x)?1:-1):(x< -55?1:-1);
 const F=joineryPlane(x+(upper?s*w/2:0),height(x,z),z+(pilgrim?s*d/2:0),s,upper);
 F.door(pilgrim);
 for(let j of [-1,1]){
   if(upper)F.windowAt(j*d*.23,h*.63,.55,.92,true);
   else F.windowAt(j*w*.31,2.27,.86,1.42,false)
 }
 F.roof(upper?d:w,h);
 if(upper&&rand()<.55)F.shade();
 detail=previous;seed=saved
}
function gradeCurve(nodes){
 const slopes=nodes.slice(1).map(([x,y],i)=>(y-nodes[i][1])/(x-nodes[i][0]));
 const m=nodes.map((n,i)=>i===0||i===nodes.length-1||slopes[i-1]*slopes[i]<=0?0:2*slopes[i-1]*slopes[i]/(slopes[i-1]+slopes[i]));
 return u=>{
   if(u<=nodes[0][0])return nodes[0][1];
   if(u>=nodes.at(-1)[0])return nodes.at(-1)[1];
   let i=0,j=nodes.length-1;
   while(j>i+1){let a=(i+j)>>1;if(nodes[a][0]>u)j=a;else i=a}
   let span=nodes[j][0]-nodes[i][0],t=(u-nodes[i][0])/span;
   return mix(nodes[i][1],nodes[j][1],t*t*(3-2*t))+span*t*(1-t)*(m[i]*(1-t)-m[j]*t)
 }
}
function pot(x,y,z,r,c){craftedPot(x,y,z,r,c)}
function house(x,z,w,d,h){
 let y=height(x,z),a=pick([0xd2ac81,0xe9cca4,0xf1ddb8,0xedd5b0,0xe2c69b]),s=pick([-1,1]);
 let k=y+h;
 box(x,y-4,z,w,h+4,d,a,2,true);mapped.push([x,z,w,d,'house']);
 box(x,k,z,w+.44,.34,d+.39,ivory,4);
 if(KIT.upper&&rand()<.55)box(x+w*.1,k+.34,z,d*.53,range(1.25,3.45),d*.63,a,2);
 detail=2;
 for(let i of [-1,1]){
  let v=z+i*(d*.5+.04);
  box(x,y-.7,v,1.48,3.18,.17,wood,5);
  {const hh=sin(x*12.9898+v*78.233)*43758.5453;if(hh-Math.floor(hh)<.36)(window.__doorways||(window.__doorways=[])).push([x,y,v+i*.11,1,0,0,i,1.46,2.4])} // an open door: the 3D view shows its room
  box(x,y+2.41,v,2,.39,.34,stone,4);
  for(let j of [-1,1]){
   box(x+j*w*.31,y+2.21,v,.86,1.48,.14,0x433128,(floor(abs(x+z+j*4))%3===0?16:5));
   box(x+j*w*.31,y+2.13,v,1.18,.14,.4,ivory);
   box(x+i*w*.5,y+h*.63,z+j*d*.23,.13,.92,.55,umber,(floor(abs(x+z+j))%4===1?16:0))
  }
 }
 if(rand()<.4){
  let c=pick([wine,blue,ochre,0x606f52]);
  face([x-2.3,y+2.75,z+s*d*.5],[x-2.3,y+2.23,z+s*(d*.5+2.2)],[x+2.3,y+2.23,z+s*(d*.5+2.2)],[x+2.3,y+2.75,z+s*d*.5],c,6,1,[0,1,0]);
  pot(x-1.55,y,z+s*(d*.5+.42),.43)
 }
 detail=0;finishHouse(x,z,w,d,h)
}
function stall(x,z,s,c){
 let y=height(x,z);
 for(let i of [-1,1])for(let j of [-1,1])box(x+i*2.94,y-1,z+j*1.6,.12,j===s?3.714:4.306,.12,wood,5);
 for(let i=0;i<9;i++){
  let l=x-3.33+i*.74,k=(i%3===0?ivory:c);
  function p(x,a){return [x,y+3.38-a*.74,z+s*(a*4-2)]}
  face(p(l,0),p(l,1),p(l+.74,1),p(l+.74,0),k,6,1,[0,1,0]);
  box(l+.37,y+2.32,z+s*2,.74,.34,.05,k,6)
 }
 box(x,y-.61,z,5.91,1.45,1.6,wood,5,true);
 detail=2;
 for(let j=-2;j<=2;j++){
  let a=x+j*1.12;
  if(rand()>.39)pot(a,y+.85,z,range(.26,.54),pick([0xd08655,0xb25734,0xe6a360]));
  else{
   box(a,y+.84,z,1.08,.19,1.16,ochre,5);
   for(let i=0;i<24;i++)rand();
   marketBasket(a,y+1.03,z)
  }
 }
 detail=0;marketWares(x,y,z,s,c)
}
export {house,heritageOlive,cityTree,stall,craftedPot,craftedAmphora,joineryPlane,marketBasket,pillar,beam,box,slab,rim};
