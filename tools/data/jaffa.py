# the light rail along Jaffa Street: every mapped piece of track and what stands at it
from geo import *
R=[(p,g) for p,g in seg if p['class']=='light_rail']
for p,g in R:
  b=g.bounds
  if -900<b[0]<1500 and -500<b[1]<1100: print(round(g.length),[round(v) for v in b],p['names'],[tuple(round(v) for v in c) for c in (g.coords[0],g.coords[-1])])
print([ (p['names'],p['class'],round(g.length)) for p,g in seg if p['names'] and 'יפו' in p['names']][:20])
