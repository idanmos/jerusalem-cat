# yards.py : the best places for the zoo's yards: long in sight of the runner, close to the way, clear of paths, houses and water
import json,math,re
from shapely.geometry import *
from shapely.ops import unary_union
d=json.load(open('../game/g/c10.json'))
def ring(a,k=10):
  x=y=0;o=[]
  for i in range(0,len(a),2):x+=a[i];y+=a[i+1];o.append((x/k,y/k))
  return o
ln=LineString(d['guide']);park=Polygon(ring(d['park']));B=unary_union([Polygon(ring(b[3])).buffer(0) for b in d['b']]);W=[Polygon(ring(w)).buffer(0) for w in d['water']];lake=unary_union(W)
P=unary_union([LineString(ring(p)) for p in d['paths'] if len(p)>3]) if d.get('paths') and isinstance(d['paths'][0],list) else LineString()
def best(name,r,s0,s1,taken,near=None,wet=False,gap=5):
  res=[]
  pts=[(s,ln.interpolate(s),ln.interpolate(min(s+9,ln.length))) for s in range(0,int(ln.length)-8,6)]
  x0,y0,x1,y1=LineString([ln.interpolate(s) for s in range(s0,s1,5)]).buffer(r+22).bounds
  for x in range(int(x0),int(x1),4):
    for z in range(int(y0),int(y1),4):
      c=Point(x,z);D=ln.distance(c)
      if D<r+gap or D>r+22 or not s0<=ln.project(c)<=s1:continue
      q=c.buffer(r)
      if not park.contains(q) or q.intersects(B) or (not wet and q.intersects(lake)) or any(math.hypot(x-t[0],z-t[1])<r+t[2]+3 for t in taken):continue
      if near and math.hypot(x-near[0],z-near[1])>near[2]:continue
      if q.intersection(P).length>9:continue
      v=0
      for s,a,b in pts:
        dx,dz=x-a.x,z-a.y;l=math.hypot(dx,dz)
        if l>95 or l<8:continue
        e=math.hypot(b.x-a.x,b.y-a.y) or 1;cs=(dx*(b.x-a.x)+dz*(b.y-a.y))/l/e
        if cs>.85:v+=min(1,30/l)*(1 if cs>.93 else .6)
      res.append((v-.03*q.intersection(P.buffer(1.5)).area/3,x,z))
  res.sort(reverse=True);v,x,z=res[0];print(name,round(v,1),(x,z,r),'s',round(ln.project(Point(x,z))),'path',round(Point(x,z).buffer(r).intersection(P).length));taken.append((x,z,r))
t=[(-3424,4318,12)]
best('giraffe',13,110,250,t);best('zebra',10,150,330,t);best('rhino',10,240,420,t);best('gazelle',11,380,560,t);best('gazelle',11,560,700,t);best('elephant',15,690,860,t,(-4060,4487,48),True)
