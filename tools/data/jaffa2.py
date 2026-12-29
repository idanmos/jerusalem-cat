from geo import *
w=box(-300,-300,1450,650)
T=shapely.line_merge(unary_union([g for p,g in seg if p['class']=='light_rail' and g.intersects(w)]))
for g in getattr(T,'geoms',[T]): 
  if g.intersects(box(150,-60,1400,640)): print(round(g.length),[(round(x),round(y)) for x,y in g.coords if -100<x<1450][:60])
