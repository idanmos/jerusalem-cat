import json,math,numpy as np,shapely,struct
from shapely.geometry import shape,Polygon,LineString,Point,box
from shapely.ops import unary_union,transform
O=(35.21265,31.7848);KX=math.cos(math.radians(31.78))*111320;KZ=110900
f=lambda x,y,z=None:((np.asarray(x)-O[0])*KX,-(np.asarray(y)-O[1])*KZ)
ll=lambda lo,la:((lo-O[0])*KX,-(la-O[1])*KZ)
def L(n): return [(r['p'],transform(f,shape(r['g']))) for r in json.load(open(n+'.json'))]
seg=L('segment');inf=L('infrastructure');land=L('land');use=L('land_use')
def street(n): 
  g=[s for p,s in seg if p['names']==n and -300<s.centroid.x<400 and -300<s.centroid.y<450];m=shapely.line_merge(unary_union(g));return max(m.geoms,key=lambda q:q.length) if m.geom_type=='MultiLineString' else m
wall=[g for p,g in inf if p['class']=='city_wall' and abs(g.coords[0][0]-ll(35.2277472,0)[0])<1][0]
