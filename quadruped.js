// How four legs, a neck, a head and a tail move, for puppets.js. Gazelles and dogs share it; each gives its own joints.
// limbs: 0 body, 1 neck, 2 head, upper and lower legs: 3/4 5/6 in front, 7/8 9/10 behind, 11 tail
// aGait: x step phase, y walk 0..1, z gallop 0..1, w leap -1..1 (gathered .. stretched)
// aLook: x head down 0..1, y turn of the head, z and w belong to the kind
const v3 = ([y, z]) => `vec3(0.,${y.toFixed(3)},${z.toFixed(3)})`;

// at: the joints as [height, z]; hips and knees are [front, behind]. wag: GLSL for the tail, a point v from `place`.
// bow: how far the neck swings when the head goes down to the ground
// The kind adds its own `bool worn()` and `vec3 paint(vec3 rest)`
export const quadruped = (at, wag, bow = 2.12) => `
attribute vec4 aGait, aLook;
vec3 about(vec3 v, vec3 o, float place, float a){ return spinX(v-o*place,a)+o*place; }
vec3 limb(vec3 v, float place){
  float l=aTag.x, ph=aGait.x, walk=aGait.y, run=aGait.z, leap=aGait.w, down=aLook.x;
  if(l>.5 && l<2.5){
    vec3 neck=${v3(at.neck)}, nape=${v3(at.nape)};
    if(l>1.5){ v=about(v,nape,place,down*${(bow * .45).toFixed(3)}+.05*sin(uTime*2.1+ph)*down); v=spinY(v-nape*place,aLook.y*.6)+nape*place; }
    v=about(v,neck,place,-down*${bow.toFixed(3)}-run*.35+.05*sin(ph*2.)*walk);
    v=spinY(v-neck*place,aLook.y*.5*(1.-down))+neck*place;
  } else if(l>2.5 && l<10.5){
    bool front=l<6.5; float side=mod(floor((l-3.)/2.),2.), lower=mod(l,2.)<.5?1.:0.;
    vec3 hip=front?${v3(at.hips[0])}:${v3(at.hips[1])}, knee=front?${v3(at.knees[0])}:${v3(at.knees[1])};
    float a=ph+side*3.1416+(front?0.:1.7), g=ph+side*.45+(front?0.:2.6);
    float swing=mix(sin(a)*.42*walk,sin(g)*.95,run)+leap*(front?-.95:.85), bend=mix(max(0.,cos(a))*.75*walk,max(0.,cos(g))*1.5,run)+(front?max(0.,-leap)*1.5:-min(leap,0.)*.8);
    if(lower>.5) v=about(v,knee,place,front?bend:-bend);
    v=about(v,hip,place,-swing);
  } else if(l>10.5) v=${wag};
  return v;
}
`;
