import sys
from geo import *
from PIL import Image,ImageDraw
x0,z0,x1,z1,k=map(float,sys.argv[1:6]);im=Image.new('RGB',(int((x1-x0)*k),int((z1-z0)*k)),'white');d=ImageDraw.Draw(im);F=lambda c:((c[0]-x0)*k,(c[1]-z0)*k)
A=box(x0,z0,x1,z1)
def P(g,**o):
  for q in getattr(g,'geoms',[g]):
    if q.geom_type=='Polygon':d.polygon([F(c) for c in q.exterior.coords],**o)
for p,g in L('land_use')+L('land'):
  if g.intersects(A) and g.area>30 and p['class'] in('park','garden','grass','forest','wood','scrub','cemetery','playground'):P(g,fill='#cfe8b8')
for p,g in L('building'):
  if g.intersects(A):P(g,fill='#e0cba8',outline='#775')
col={'steps':'red','footway':'#66c','path':'#a40','pedestrian':'#96c'}
for p,g in L('segment'):
  if g.geom_type=='LineString' and g.intersects(A):d.line([F(c) for c in g.coords],fill=col.get(p['class'],'#999'),width=3)
for p,g in L('infrastructure'):
  if g.intersects(A):c=g.centroid;d.text(F((c.x,c.y)),str(p['class'])[:14],fill='green')
s=50
for v in range(int(x0//s*s),int(x1),s):d.line([F((v,z0)),F((v,z1))],fill='#9cf');d.text(F((v,z0+3)),str(v),fill='blue')
for v in range(int(z0//s*s),int(z1),s):d.line([F((x0,v)),F((x1,v))],fill='#9cf');d.text(F((x0+2,v)),str(v),fill='blue')
im.save('shots/plan.png')
