from geo import *;from hills import hills
import inspect;print(inspect.getsource(hills)[:900])
G=[(-4550,1850),(-4575,1905),(-4620,1925),(-4665,1922),(-4705,1915),(-4740,1925),(-4755,1955),(-4772,1985),(-4800,2020),(-4830,2060),(-4855,2105),(-4892,2135),(-4915,2150),(-4960,2158),(-5010,2150),(-5060,2165),(-5085,2190),(-5085,2230),(-5108,2255),(-5128,2292),(-5115,2325),(-5125,2355),(-5150,2372)]
ln=LineString(G);print(ln.length);h=hills(-4860,2110,560,141);print(h.shape)
def at(x,z):
  i=(x+4860+560)/8;j=(z-2110+560)/8;return h[int(j),int(i)]
print([round(float(at(*ln.interpolate(s).coords[0]))) for s in range(0,int(ln.length),40)])
for n,x,z in[('john',-4683,1877),('mosque',-4863,2169),('visit',-5188,2257),('gorny',-5202,2398),('sion',-5000,1800)]:print(n,round(float(at(x,z))))
for p,q in L('building'):
  if p['names'] in('כנסיית המנזר הרוסי','מסגד המעיין','כנסיית הביקור','כנסיית יוחנן בהרים','Gornensky Convent'):print(p['names'],[(round(a-q.centroid.x,1),round(b-q.centroid.y,1)) for a,b in q.exterior.coords],round(q.centroid.x),round(q.centroid.y))
for p,q in L('building'):
  if q.intersects(ln):print('over',p['names'],round(ln.project(q.centroid)),round(q.area))
