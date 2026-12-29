# the plan of Jaffa Street with metre marks, to place the route by eye
from geo import *
from PIL import Image,ImageDraw
import sys
x0,y0,x1,y1=[int(v) for v in sys.argv[1:5]];k=float(sys.argv[5])
im=Image.new('RGB',(int((x1-x0)*k),int((y1-y0)*k)),'white');d=ImageDraw.Draw(im);F=lambda c:((c[0]-x0)*k,(c[1]-y0)*k)
w=box(x0,y0,x1,y1)
for p,g in L('building'):
  for q in getattr(g,'geoms',[g]):
    if q.intersects(w):d.polygon([F(c) for c in q.exterior.coords],fill=(225,205,170),outline=(120,90,60))
    if q.intersects(w) and p['names']:d.text(F(q.centroid.coords[0]),str(p['names'])[::-1][:22],fill='black')
for p,g in seg:
  if g.geom_type=='LineString' and g.intersects(w):d.line([F(c) for c in g.coords],fill=(220,30,30) if p['class']=='light_rail' else (190,190,210),width=2 if p['class']=='light_rail' else 1)
for x in range(x0//50*50,x1,50):d.line([F((x,y0)),F((x,y1))],fill=(210,230,255));d.text(F((x,y0+2)),str(x),fill='blue')
for y in range(y0//50*50,y1,50):d.line([F((x0,y)),F((x1,y))],fill=(210,230,255));d.text(F((x0+1,y)),str(y),fill='blue')
for a in sys.argv[6:]:
  g=json.loads(a);d.line([F(c) for c in g],fill=(0,150,0),width=3)
im.save('shots/jplan.png');print(im.size)
