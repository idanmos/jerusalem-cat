
from geo import L,ll
from PIL import Image,ImageDraw
import math
E=lambda:0
B=L('building');S=L('segment');U=L('land_use');W=L('water');I=L('infrastructure');N=L('land')
park=[g for p,g in U if p['names']=='עמק הצבאים'][0];print('park',[round(v) for v in park.bounds],round(park.area))
x0,y0,x1,y1=park.buffer(60).bounds;k=1500/(y1-y0);im=Image.new('RGB',(int((x1-x0)*k),1500),'white');d=ImageDraw.Draw(im);F=lambda c:((c[0]-x0)*k,(c[1]-y0)*k)
def draw(g,**o):
  for q in getattr(g,'geoms',[g]):
    if q.geom_type=='Polygon':d.polygon([F(c) for c in q.exterior.coords],**o)
draw(park,fill='#dfeecb',outline='red')
for p,g in N+U:
  if p['class'] in('scrub','wood','forest','grass','orchard','farmland','meadow') and g.area<6e4:draw(g,fill='#bfe0a0')
for p,g in W:
  if g.geom_type=='LineString':d.line([F(c) for c in g.coords],fill='blue',width=3)
  elif 'olygon' in g.geom_type and g.area<1e5:draw(g,fill='#6af');c=g.centroid;(park.contains(c) and print('water',p['class'],round(c.x),round(c.y),round(g.area),[round(v) for v in g.bounds]))
for p,g in B:draw(g,fill='#caa',outline='#855')
for p,g in S:
  if g.geom_type=='LineString':d.line([F(c) for c in g.coords],fill={'footway':'#c60','path':'#a40','track':'#730','cycleway':'purple','steps':'red'}.get(p['class'],'#999'),width=3)
seen={}
for p,g in I:
  c=g.centroid
  if park.buffer(5).contains(c):d.ellipse([F((c.x,c.y))[0]-4,F((c.x,c.y))[1]-4,F((c.x,c.y))[0]+4,F((c.x,c.y))[1]+4],fill='black');d.text(F((c.x+4,c.y)),str(p['class']),fill='black');seen[p['class']]=seen.get(p['class'],0)+1
print(seen);print({p['class'] for p,g in S if g.intersects(park)});print('bld',[(p['names'],p['class'],round(g.area),round(g.centroid.x),round(g.centroid.y)) for p,g in B if g.intersects(park)])
for X in range(int(x0//50*50),int(x1),50):d.line([F((X,y0)),F((X,y1))],fill='#eee' if X%100 else '#bbb');d.text(F((X,y0+5)),str(X),fill='black')
for Y in range(int(y0//50*50),int(y1),50):d.line([F((x0,Y)),F((x1,Y))],fill='#eee' if Y%100 else '#bbb');d.text(F((x0+2,Y)),str(Y),fill='black')
im.save('shots/valley.png');print(im.size)
