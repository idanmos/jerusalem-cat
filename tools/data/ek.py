from geo import *
from PIL import Image,ImageDraw,ImageFont
bx=box(-5250,1450,-4250,2500)
for n in('building','land_use','land','infrastructure','water'):
  for p,q in L(n):
    if q.intersects(bx) and p['names']:print(n,p['names'],p['class'],p.get('height'),p.get('num_floors'),p.get('roof_shape'),round(q.centroid.x),round(q.centroid.y),round(q.area))
s={}
for p,g in seg:
  if g.intersects(bx) and p['names']:s.setdefault((p['names'],p['class']),[]).append((round(g.centroid.x),round(g.centroid.y),round(g.length)))
for k,v in s.items():print(k,v[:4])
S=1.7;im=Image.new('RGB',(int(1000*S),int(1050*S)),'white');d=ImageDraw.Draw(im);F=lambda c:((c[0]+5250)*S,(c[1]-1450)*S)
for p,q in use+land:
  if q.intersects(bx) and 'Polygon' in q.geom_type:
    for t in getattr(q,'geoms',[q]):d.polygon([F(c) for c in t.exterior.coords],fill={'cemetery':'#cde','forest':'#bdb','wood':'#bdb'}.get(p['class'],'#e4f2dc'))
for p,g in seg:
  if g.intersects(bx) and g.geom_type=='LineString':d.line([F(c) for c in g.coords],fill={'footway':'#d80','path':'#d80','steps':'#e0a'}.get(p['class'],'#888'),width=2 if p['class'] in('footway','path','steps','track') else 5)
for p,q in L('building'):
  if q.intersects(bx):
    for t in getattr(q,'geoms',[q]):d.polygon([F(c) for c in t.exterior.coords],fill='#c33' if p['names'] else '#a98',outline='#543')
for i in range(-5250,-4250,100):d.line([F((i,1450)),F((i,2500))],fill='#ccf');d.text(F((i,1452)),str(i),fill='blue')
for i in range(1450,2500,50):
  if i%100==0:d.line([F((-5250,i)),F((-4250,i))],fill='#ccf');d.text(F((-5248,i)),str(i),fill='blue')
im.save('shots/ek.png');print(sum(q.intersects(bx) for p,q in L('building')))
