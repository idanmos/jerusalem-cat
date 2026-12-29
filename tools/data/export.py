from geo import *
import random,sys,collections
from PIL import Image,ImageDraw,ImageFilter
from shapely import affinity
from shapely.strtree import STRtree
OUT='../../g/';import os;os.makedirs(OUT,exist_ok=True)
rail=sorted([g for p,g in seg if p['class']=='light_rail' and g.distance(Point(-60,-115))<30],key=lambda g:-g.length)[0]
cs=[c for c in rail.coords if -330<c[0]<-34 and -200<c[1]<-60]
if cs[0][0]<cs[-1][0]: cs=cs[::-1]
GU=[ [(4,-93),(12,-68),(17,-38),(18.7,-21.7),(21.5,5),(23.6,23),(25.5,40),(30,60),(27,80),(12,88),(-6,82),(-17,68),(-23.5,48),(-24.2,0),(-26,-40),(-27,-72),(-31,-96)]+[(x,z) for x,z in cs if x<-46],
 [(60,124),(65,170),(64,215),(60,246),(72,258),(95,257),(125,257),(150,248),(166,225),(170,190),(172,166),(184,150),(202,148),(213,160),(212,190),(210,222),(206,250),(200,285)],
 [(1431,972),(1428,1000),(1435,1040),(1432,1085),(1430,1138),(1428,1207),(1432,1254),(1432,1300),(1446,1318),(1511,1319),(1595,1320),(1622,1318),(1648,1296),(1660,1262),(1665,1236),(1690,1200),(1700,1150),(1710,1112),(1733,1084),(1752,1066)],
 # Gazelle Valley: the main path from the north, along the stream, over the bird pond and the big lake, to the visitors' centre
 [(-1662,2420),(-1640,2465),(-1621,2505),(-1614,2560),(-1607,2625),(-1604,2652),(-1621,2690),(-1631,2720),(-1632,2760),(-1632,2800),(-1624,2832),(-1604,2856),(-1588,2880),(-1585,2912),(-1596,2940),(-1606,2975),(-1605,3003),(-1592,3003),(-1580,2982),(-1570,2958),(-1535,2945),(-1475,2912),(-1432,2889)] ]
# Jaffa Street: over the shops on its south side, down to the light rail, over the houses of Zion Square, the rail again, up to City Hall
def way(a,b): # the track that runs from a to b
  import networkx as nx
  G=nx.DiGraph()
  for p,g in seg:
    if p['class']=='light_rail':
      c=[(round(x,2),round(y,2)) for x,y in g.coords]
      for u,v in zip(c,c[1:]): d=math.dist(u,v);G.add_edge(u,v,w=d);G.add_edge(v,u,w=d)
  k=lambda q:min(G.nodes,key=lambda n:math.dist(n,q));return nx.shortest_path(G,k(a),k(b),'w')
TR=[way((189,-11),(1070,578)),way((191,-14),(1071,573))]
mid=lambda a,b:[tuple(round((u+v)/2,1) for u,v in zip(p,LineString(TR[1]).interpolate(LineString(TR[1]).project(Point(p))).coords[0])) for p in TR[0] if a<p[0]<b]
GU.append([(266,68),(300,92),(345,112),(378,128),(402,130)]+mid(418,636)+[(648,284),(662,287),(690,300),(722,322),(752,346),(766,368),(776,391)]+mid(785,892)+[(905,476),(928,460),(948,442)])
GU+=[ # Yemin Moshe: Bloomfield Garden, the rows of red roofs, the windmill, Mishkenot Sha'ananim, the Cinematheque
 [(1150,1128),(1146,1180),(1140,1225),(1142,1290),(1140,1340),(1133,1385),(1130,1425),(1128,1462),(1135,1480),(1141,1484),(1146,1490),(1150,1498),(1154,1507),(1159.5,1520),(1160.5,1574),(1170,1605),(1200,1625),(1232,1630),(1252,1640)],None,
 # The Old City: roofs of the Jewish Quarter by Habad Street, over the covered markets, over Khan ez-Zeit, along Via Dolorosa, to the viewing roof of the Austrian Hospice
 [(1700,1150),(1704,1100),(1706,1060),(1710,1030),(1721,1000),(1730,955),(1736,915),(1738,880),(1739,840),(1737,800),(1734,750),(1734,700),(1735,655),(1739,624),(1762,609),(1800,600),(1830,590),(1839,568),(1836,538),(1838,508)] ]
GU+=[ # Mount Scopus: down the botanical garden, over the bridge to the old National Library, Beit Hillel above the amphitheatre, and along the southern edge of the campus, above the Old City
 [(2874,-1092),(2900,-1070),(2927,-1044),(2965,-1002),(2997,-970),(3020,-945),(3040,-912),(3053,-868),(3066,-846),(3085,-825),(3105,-808),(3125,-780),(3140,-755),(3140,-725),(3118,-692),(3085,-674),(3050,-690),(3015,-712),(2983,-731),(2945,-738),(2915,-742)],
 # Sacher Park, from its north gate by the main paths down the valley, to the crossing of Ruppin Road
 [(-424,232),(-428,262),(-460,284),(-490,312),(-510,350),(-510,385),(-502,425),(-482,462),(-462,500),(-468,535),(-478,570),(-478,620),(-471,665),(-470,720),(-466,775),(-458,812),(-440,842),(-430,880),(-420,920)] ]
GU.append( # The Biblical Zoo: from the big lake past the waterfowl lake, by the savannah, along Elephants' Road, to Noah's Ark
 [(-3434,4240),(-3439,4270),(-3443,4300),(-3458,4330),(-3463,4355),(-3476,4370),(-3500,4379),(-3531,4384),(-3548,4394),(-3569,4420),(-3585,4446),(-3595,4465),(-3615,4473),(-3665,4479),(-3706,4480),(-3728,4467),(-3757,4466),(-3780,4474),(-3821,4475),(-3839,4465),(-3860,4458),(-3880,4470),(-3915,4471),(-3940,4470),(-3962,4479),(-3983,4480),(-4001,4466),(-4035,4454),(-4055,4446),(-4090,4441),(-4112,4430),(-4130,4411)])
GU[6]=[(-5148,2492),(-5146,2445),(-5140,2402),(-5128,2365),(-5115,2325),(-5126,2292),(-5108,2255),(-5085,2230),(-5082,2190),(-5060,2165),(-5010,2150),(-4960,2158),(-4915,2150),(-4892,2135),(-4855,2105),(-4830,2060),(-4800,2020),(-4778,1990),(-4762,1966)] # Ein Karem: from the viewpoint over the Russian cathedral, down the stairs by the Visitation, past Mary's Spring and up HaMaayan Street, to the tower of St John
# where the animals are: the kinds and their order are the zoo's own, the exact outlines are ours
YARDS={10:[('flamingo',-3424,4318,22,14),('giraffe',-3481,4342,13,4),('zebra',-3592,4481,10,6),('rhino',-3666,4496,10,2),('gazelle',-3771,4448,11,7),('gazelle',-3877,4449,11,6),('elephant',-4059,4466,15,4)]}
WILD={3:'עמק הצבאים',9:'גן סאקר',10:'גן החיות התנכי'}; OLD={2,7}; ONLY=[int(a) for a in sys.argv[1:]] or [i for i,g in enumerate(GU) if g]
B=[(p,q) for p,g in L('building') for q in getattr(g,'geoms',[g]) if q.area>9 and p['class']!='roof']
alley=unary_union([g for p,g in seg if p['class'] in('pedestrian','footway','living_street','service') and g.intersects(box(-22,-100,50,104))]).buffer(1.7)
stock={'משכן הכנסת':-1,'كنيسة القيامة':12,'الكنيسة اللوثرية':17,'التكية النمساوية للعائلة المقدسة':13,'בית הכנסת החורבה':-1,'قبة الصخرة כיפת הסלע':-1,'מגדל דוד':8,'כנסיית יוחנן בהרים':-1,'כנסיית הביקור':-1,'מסגד המעיין':-1,'כנסיית המנזר הרוסי':-1,'בניין כלל':56,'מרכז כלל':11,'מוזיאון אסירי המחתרות':6.5,'בית מעצר ירושלים':9,'בית משפט השלום':9.5,'Nikolai Pilgrims Hostel':10.5,'בתי פיינגולד':10}
HECHT=next(q for p,q in B if p['names']=='בית הכנסת הכט')
ISLAND=affinity.rotate(affinity.scale(Point(-1656,2968).buffer(13,4),1.25,.9),25)
def rounded(q): # a shore is rounder than its few points on the map
  t=q.buffer(-6).buffer(14).buffer(-8).simplify(.35)
  return t if q.area>1000 and t.geom_type=='Polygon' and t.area>q.area*.85 else q.simplify(1)
AVIARY=dict(tropical='צפרייה טרופית',lories='צפריית הלורים')
ABBEY=[1561,1403]
def terraces(ln,h,H,roads,near,flat): # farming terraces: walls of field stone along the true height lines of the open slopes; which slopes have them is an estimate
  import contourpy
  cx,cz,half,n=H;ax=np.linspace(-half,half,n);lines=contourpy.contour_generator(ax+cx,ax+cz,h);R=random.Random(6);walls=[];vines=[]
  keep=ln.buffer(120).difference(unary_union([ln.buffer(8),roads.buffer(1)]+[Point(x,z).buffer(r+6) for x,z,r in flat]))
  for up in np.arange(h.min()//3*3,h.max(),3):
    for c in lines.lines(up):
      if len(c)<3:continue
      for part in getattr(o:=LineString(c).simplify(.6).intersection(keep),'geoms',[o]):
        at=0
        while part.geom_type=='LineString' and at<part.length-9:
          long=min(R.uniform(14,46),part.length-at);w=shapely.ops.substring(part,at,at+long);at+=long+R.uniform(3,14)
          if near.query(w.buffer(3),predicate='intersects').size or w.length<8:continue
          walls.append(I(w.coords))
          if R.random()<.3:
            v=w.parallel_offset(2.6,'left' if R.random()<.5 else 'right')
            if v.geom_type=='LineString' and v.length>8 and keep.contains(v) and not near.query(v.buffer(2),predicate='intersects').size:vines+=[[round(q.x,1),round(q.y,1)] for q in(v.interpolate(t) for t in np.arange(1,v.length,2.2))]
  return dict(walls=walls,vines=vines)
QUARTERS=box(35,133,232,305) # Ohel Moshe, Mazkeret Moshe and the small quarters beside them
JAFFA=dict(generali="בניין ג'נרלי",trinity='השילוש הקדוש',hall='1 עיריית ירושלים')
WHITE={'בניין כלל','מרכז כלל','בצלאל אקדמיה לאמנות ועיצוב'} # smooth white stone; height of the tower: Wikipedia, 15 floors, 56 m
def quarter(c): # how common domes and red roofs are: red tiles in the Christian quarter, round domes in the Muslim one, the Jewish one rebuilt after 1967
  if c.x>2000:return .1,0
  if c.y<893:return (.18,.34) if c.x<1722 else (.52,.03)
  return (.3,.06) if c.x<1712 else (.08,.05)
def parcels(p,q,R):
  if q.intersects(box(-20,-98,38,100)) and q.area>900: q=q.difference(alley)
  out=[]
  for g in getattr(q,'geoms',[q]):
    m=g.minimum_rotated_rectangle
    if p['names'] or (p['num_floors'] or 0)>4 or g.area<420 or m.geom_type!='Polygon': out.append(g);continue
    c=list(m.exterior.coords);a=c[0:2];b=c[1:3];la=math.dist(*a);lb=math.dist(*b);ang=math.atan2(a[1][1]-a[0][1],a[1][0]-a[0][0]);r=affinity.rotate(g,-ang,origin=c[0],use_radians=True);x0,y0,x1,y1=r.bounds
    nx=max(1,round((x1-x0)/(13 if x1-x0>19 else 99)));ny=max(1,round((y1-y0)/(13 if y1-y0>19 else 99)))
    for i in range(nx):
      for j in range(ny):
        t=r.intersection(box(x0+(x1-x0)*i/nx,y0+(y1-y0)*j/ny,x0+(x1-x0)*(i+1)/nx,y0+(y1-y0)*(j+1)/ny))
        out+= [affinity.rotate(k,ang,origin=c[0],use_radians=True) for k in getattr(t,'geoms',[t]) if k.geom_type=='Polygon' and k.area>8]
  return out
I=lambda c:[v for x,y in c for v in(round(x*10),round(y*10))]
def ring(c): # dm, delta coded, counter-clockwise seen from above with z to the south
  c=list(c)[:-1];o=[];P=(0,0)
  for x,y in c: x=round(x*10);y=round(y*10);o+=[x-P[0],y-P[1]];P=(x,y)
  return o
R0=lambda q:random.Random(int(q.area*10)).random() # the same chance for the same house, every time
def hip(q,h):
  bands=[];step=max(1.0,math.sqrt(q.area)/7);cur=[q];z=0
  for k in range(9):
    nxt=[]
    for g in cur:
      s=g.buffer(-step,join_style=2,mitre_limit=8);kids=[t for t in getattr(s,'geoms',[s]) if not t.is_empty and t.area>1.2] if k<8 else []
      kids=[Polygon(t.exterior).simplify(.12) for t in kids];kids=[t for t in kids if t.is_valid and t.area>1]
      bands.append([round(z*10),round((z+step*.48)*10),ring(g.exterior.coords)]+[ring(t.exterior.coords) for t in kids]);nxt+=kids
    cur=nxt;z+=step*.48
    if not cur:break
  return bands
tot=0;jf=[(s,p) for p,s in seg if p['class']=='light_rail']
wet=L('water');
for lv,g in enumerate(GU):
  if lv not in ONLY:continue
  if lv in WILD:park=max([q for p,q in use if p['names']==WILD[lv]],key=lambda q:q.area);brook=unary_union([q for p,q in wet if p['class']=='stream' and q.intersects(park)])
  ln=LineString(g);random.seed(5+lv);out=[];A=[];area=ln.buffer(340 if lv in(2,3,6,7,8,9) else 330);old=lv in OLD
  for p,q in B:
    if not area.intersects(q):continue
    if lv==0 and q.contains(Point(38,-114)):SUN=Polygon([(33.7,-109),(43.3,-106),(50.3,-128),(41,-131)]).intersection(q);q=q.difference(SUN.buffer(.02)) # the sundial house, one narrow front of the row
    if lv==2 and (p['names']=='מגדל דוד' and q.area>3000 or q.contains(Point(1612,1320)) or q.centroid.within(box(1433,935,1477,1006)) and q.area<900):continue # the citadel and Zion Gate are in walls.js
    if lv==10 and p['names'] in AVIARY.values():continue # nets, in zoo.js
    if lv==8:
      if p['names']=='בית הכנסת הכט':continue # in scopus.js
      if q.area>15000: # the outline of the humanities covers the synagogue: open the side its window looks to
        away=unary_union([HECHT.buffer(4),affinity.translate(HECHT.buffer(9),-54,72)]).convex_hull;q=max(getattr(q.difference(away),'geoms',[q.difference(away)]),key=lambda t:t.area)
    if lv==5 and q.contains(Point(1160.5,1530)):continue # Mishkenot Sha'ananim, in moshe.js
    if lv==4 and p['names'] in JAFFA.values():continue # drawn by hand in jaffa.js
    if stock.get(p['names'])==-1 or q.contains(Point(1091,1473)) or q.contains(Point(3202,-905)) or q.contains(Point(-4150,4385)):continue # the windmill, the tower and the ark are built by hand
    yemin=lv==6 and R0(q)<.3 or lv==5 and q.intersects(box(1080,1205,1236,1462))
    s=int(abs(q.centroid.x*13+q.centroid.y*7))%997;R=random.Random(s);hp=yemin or p['roof_shape'] in('hipped','gabled','pyramidal');n=p['num_floors']
    zoo=lv in(3,10) and park.contains(q.centroid);q=q.simplify(.25);wing=q.area>150 and q.intersects(box(-745,770,-540,1030)) or lv==3 and zoo or zoo and (q.area>180 or R.random()<.5) # the low wings of the Knesset, the pavilions of the zoo
    if zoo:hp=not wing
    for k in ([q] if wing else parcels(p,q,R)):
      k=Polygon(k.exterior).simplify(.15);
      if not k.is_valid or k.area<8:continue
      if old:hp=p['roof_shape'] in('hipped','gabled','pyramidal')
      k=shapely.geometry.polygon.orient(k,1);a=k.area;nahl=k.centroid.y>95 and lv<2 or lv in(5,6)
      h=stock.get(p['names']) or (n*3.1+1 if n else 0) or (p['height'] or 0)
      if zoo:h=min(h or 9,3.3+R.random()*1.1)
      elif wing:h=6.5
      if not h:
        if a<55:h=3.2+R.random()
        elif old:h=R.choice([4.2,6.6,7.2,8.4,9.8])+R.random()
        elif q.intersects(box(-20,-98,38,100)):h=5.6+R.random()*1.6
        elif q.intersects(QUARTERS):h=R.choice([4.4,4.8,5,7.2,7.6,7.8] if R.random()<.85 else [10.4])+R.random()*.6 # one and two floors, now and then a later addition
        elif lv==8 and p['names']=='המכון לארכאולוגיה':h=8.2 # two floors by its own site, the wing of 1972 is higher
        elif lv==8 and a>600:h=R.choice([10.4,13.5,16.6])+R.random()
        elif lv==4 and a>260:h=R.choice([10.4,13.5,16.6,19.7])+R.random()
        elif hp:h=R.choice([4.4,5,7.2,7.8] if nahl else [7.4,8,10.6])+R.random()*.6
        else:h=R.choice([7.6,9.8,10.4,12.8] if a>120 else [4.4,6.8,7.4])+R.random()*.8
      dome,red=quarter(k.centroid) if old else (0,0)
      dom=old and not hp and not n and 40<a<420 and R.random()<dome
      if old and not dom and not n and 60<a<420 and R0(k)<red:hp=True
      out.append([4 if p['names'] in WHITE else 3 if wing else 1 if hp else 2 if dom else 0,round(h*10),s if len(out)%1==0 else s,ring(k.exterior.coords)]+(hip(k,h) if hp and not wing else []));tot+=1
  tr=[(round(t.x*10),round(t.y*10)) for p,t in land if p['class']=='tree' and t.geom_type=='Point' and area.contains(t)]
  # green places without mapped trees get a few of their own
  near=STRtree([q for p,q in B]);green=[q for p,q in use+land if q.geom_type in('Polygon','MultiPolygon') and p['names']!='רחבת הדקלים' and (p['class'] in('park','garden','forest','scrub','wood','grass','cemetery','recreation_ground','playground','village_green') or p['subtype'] in('park','forest')) and q.intersects(area)]
  GR=unary_union([q.buffer(0) for q in green]) if green else Polygon();b=area.bounds;R=random.Random(3);roads=unary_union([s.buffer(3) for p,s in seg if s.intersects(area)]);N=0
  for _ in range(9000):
    t=Point(R.uniform(b[0],b[2]),R.uniform(b[1],b[3]))
    if not area.contains(t) or ln.distance(t)<9:continue
    inn=GR.contains(t)
    if lv in WILD and park.contains(t) and R.random()>(.5 if not brook.is_empty and brook.distance(t)<14 else .2 if lv==9 else .34 if lv==10 else .13):continue
    if R.random()>(.55 if inn else .34 if lv==6 else .13) or roads.contains(t) or near.query(t.buffer(1.8),predicate='intersects').size:continue
    tr.append((round(t.x*10),round(t.y*10)));N+=1
  if lv==9: # rows of trees shade the paths of the park
    for _ in range(620):
      o=ln.interpolate(R.uniform(0,ln.length));t=Point(o.x+R.uniform(-42,42),o.y+R.uniform(-42,42))
      if ln.distance(t)>8 and park.contains(t) and not roads.contains(t) and not near.query(t.buffer(1.8),predicate='intersects').size and R.random()<.5:tr.insert(0,(round(t.x*10),round(t.y*10)))
  if lv==8:
    garden=max([q for p,q in use if p['names']=='הגן הבוטני הלאומי'],key=lambda q:q.area);gx=garden.bounds
    for _ in range(1500):
      t=Point(R.uniform(gx[0],gx[2]),R.uniform(gx[1],gx[3]))
      if garden.contains(t) and 7<ln.distance(t) and not roads.contains(t) and not near.query(t.buffer(1.8),predicate='intersects').size and all((t.x-a/10)**2+(t.y-b/10)**2>14 for a,b in tr[:340]):tr.insert(0,(round(t.x*10),round(t.y*10)))
  if lv==4:tr=[t for t in tr if all(q.distance(Point(t[0]/10,t[1]/10))>3.4 for q,_ in jf)]
  yards=YARDS.get(lv,[]);tr=[t for t in tr if all((t[0]/10-x)**2+(t[1]/10-z)**2>(rr+2.5)**2 for _,x,z,rr,_n in yards)]
  if lv==10: # the zoo is a wooded slope: the trees near the way come first
    for _ in range(1100):
      o=ln.interpolate(R.uniform(0,ln.length));t=Point(o.x+R.uniform(-55,55),o.y+R.uniform(-55,55))
      if ln.distance(t)>8 and park.contains(t) and not roads.contains(t) and not any(q.contains(t) for p,q in wet if q.intersects(area)) and not near.query(t.buffer(1.8),predicate='intersects').size and R.random()<.55 and all((t.x-x)**2+(t.y-z)**2>(rr+2.5)**2 for _k,x,z,rr,_n in yards):tr.append((round(t.x*10),round(t.y*10)))
    # nothing stands between the runner and the animals, or the ark at the end
    sight=[]
    for x,z,rr in [(x,z,rr) for _k,x,z,rr,_n in yards]+[(-4150,4385,13)]:
      at=ln.project(Point(x,z));sight.append(unary_union([Point(x,z).buffer(rr+2),LineString([ln.interpolate(max(0,at-60)),ln.interpolate(max(1,at-8))])]).convex_hull)
    tr=[t for t in tr if not any(q.contains(Point(t[0]/10,t[1]/10)) for q in sight)]
    tr.sort(key=lambda t:ln.distance(Point(t[0]/10,t[1]/10)))
  if lv==6:tr.sort(key=lambda t:ln.distance(Point(t[0]/10,t[1]/10))*R.uniform(.5,1.5))
  if lv in WILD: # no tree stands in the water
    pools=unary_union([Polygon(q.exterior).buffer(1.5) for p,q in wet if q.geom_type=='Polygon' and park.contains(q)]);tr=[t for t in tr if not pools.contains(Point(t[0]/10,t[1]/10))]
    if lv==10: # the gardens inside the aviaries
      for q in [q for p,q in B if p['names'] in AVIARY.values()]:
        a0,b0,a1,b1=q.bounds
        for _ in range(60):
          t=Point(R.uniform(a0,a1),R.uniform(b0,b1))
          if q.buffer(-3).contains(t) and all((t.x-u/10)**2+(t.y-v/10)**2>18 for u,v in tr[:40]):tr.insert(0,(round(t.x*10),round(t.y*10)))
    if lv==3:tr=[(-16600,29650),(-16505,29712),(-16620,29730)]+tr
  tr=tr[:1500]
  # paint of the ground: red asphalt, green soil, blue paving
  x0,y0,x1,y1=[round(v) for v in ln.buffer(200).bounds];S=2048;k=S/max(x1-x0,y1-y0);im=Image.new('RGB',(S,S),(0,170,30) if lv in(5,6,8) else (0,40,120));d=ImageDraw.Draw(im);F=lambda c:((c[0]-x0)*k,(c[1]-y0)*k)
  for q in green:
    for t in getattr(q,'geoms',[q]):
      if t.geom_type=='Polygon':d.polygon([F(c) for c in t.exterior.coords],fill=(0,230,0))
  if lv in WILD:d.polygon([F(c) for c in park.exterior.coords],fill=(0,230,0))
  if lv==5: # the lawns of Bloomfield Garden and the park around it
    for p,q in use:
      if p['class']=='park' and (p['names']=='גן בלומפילד' or q.contains(Point(1118,1663))):d.polygon([F(c) for c in q.exterior.coords],fill=(0,255,0))
  if lv==8: # the National Botanical Garden: its own mark in the paint, its paths, and many more trees
    for p,q in use: # the lawns of the campus
      if p['class'] in('park','garden') and q.geom_type=='Polygon' and q.area<20000 and q.intersects(area):d.polygon([F(c) for c in q.exterior.coords],fill=(0,255,0))
    d.polygon([F(c) for c in garden.exterior.coords],fill=(0,255,0))
    J_garden={'garden':ring(garden.simplify(1).exterior.coords),'paths':[I(q.simplify(.4).coords) for p,q in seg if q.geom_type=='LineString' and p['class'] in('path','track','footway','steps') and q.intersects(garden)]}
  W={'motorway':15,'motorway_link':7,'primary':13,'secondary':11,'trunk':15,'tertiary':8,'residential':6.4,'service':4.2,'unclassified':6,'living_street':5}
  for ps in(0,1):
    for p,s in seg:
      if s.geom_type!='LineString' or not s.intersects(box(x0,y0,x1,y1)):continue
      a=p['class'] in W
      w=(W.get(p['class'],3.4)+(3.6 if not ps and a else 0))*k
      if ps==0 or a: 
        col=(255,0,0) if ps and a else (0,0,255);pts=[F(c) for c in s.coords];d.line(pts,fill=col,width=max(1,round(w)),joint='curve')
        for c in pts:d.ellipse([c[0]-w/2,c[1]-w/2,c[0]+w/2,c[1]+w/2],fill=col)
  # today's Jaffa street is for the light rail and people: paved
  for s,p in jf:
    if s.geom_type=='LineString':d.line([F(c) for c in s.coords],fill=(0,0,255),width=round(7*k))
  im.filter(ImageFilter.GaussianBlur(1)).save(OUT+f'gr{lv}.webp',quality=70)
  nm=[[p['names'],I([s.interpolate(t,normalized=True).coords[0] for t in(0,.25,.5,.75,1)])] for p,s in seg if p['names'] and s.geom_type=='LineString' and s.distance(ln)<40]
  # parked cars along the kerb
  cars=[]
  for p,s in seg:
    if p['class'] in('residential','tertiary','unclassified') and s.geom_type=='LineString' and s.intersects(area) and s.length>25:
      t=8
      while t<s.length-8:
        if R.random()<.55:
          a=s.interpolate(t);e=s.interpolate(t+1);yaw=math.atan2(e.x-a.x,e.y-a.y);w=W[p['class']]/2-1.0;sd=R.choice([-1,1]);c=(a.x+math.cos(yaw)*w*sd,a.y-math.sin(yaw)*w*sd)
          if not near.query(Point(c).buffer(1),predicate='intersects').size and all(q.distance(Point(c))>4 for q,_ in jf):cars+= [round(c[0]*10),round(c[1]*10),round(yaw*100)]
        t+=R.uniform(5.6,13)
  J={'guide':[[round(x,1),round(y,1)] for x,y in g],'b':out,'trees':[v for t in tr for v in t],'cars':cars[:2100],'ground':[x0,y0,max(x1-x0,y1-y0)],'names':nm}
  if lv in WILD or lv in(6,8):
    from hills import hills
    c=ln.envelope.centroid;H=[round(c.x),round(c.y),560,141];h=hills(*H)
    J['hills']={'grid':H,'h':np.round(h*10-7000).astype(int).ravel().tolist()}
  if lv==6:J['green']=.6;J['steep']=.5;J['level']=[[-5188,2257,24],[-5202,2398,30],[-4683,1877,26]];J['own']={k:ring(shapely.geometry.polygon.orient(q,1).exterior.coords) for k,n in dict(john='כנסיית יוחנן בהרים',visit='כנסיית הביקור',spring='מסגד המעיין').items() for p,q in B if p['names']==n}
  if lv==6:J['put']=terraces(ln,h,H,roads,near,J['level'])
  if lv==8:J.update(J_garden)
  if yards:J['yards']=[dict(kind=k,x=x,z=z,r=rr,n=n) for k,x,z,rr,n in yards]
  if lv in WILD:
    J['isles']=[ring(i.coords) for p,q in wet if q.geom_type=='Polygon' and park.contains(q) for i in q.interiors]
    J['water']=[ring(rounded(q).exterior.coords) for p,q in wet if q.geom_type=='Polygon' and park.contains(q) and q.area>(150 if lv==10 else 60)]
    J['streams']=[I(q.simplify(.5).coords) for p,q in wet if q.geom_type=='LineString' and q.intersects(park)]
    J['paths']=[I(q.simplify(.4).coords) for p,q in seg if q.geom_type=='LineString' and p['class'] in('path','track','footway','steps') and q.intersects(park.buffer(20))]
    if lv==3: # an island made by hand, with a bridge: known from sources, its place is an estimate
      J['isles']=[ring(ISLAND.exterior.coords)];J['put']=dict(fence=[[round(x,1),round(z,1)] for x,z in list(park.simplify(1).exterior.coords)[:-1]],gates=[[-1549,2550],[-1723,2357],[-1420,2939],[-1414,2888],[-1375,2841],[-1401,2883]],bridge=[[-1639.5,3027],[-1653,2976]])
    J['park']=ring(park.simplify(1).exterior.coords)
  if lv==0:J['own']={'sun':ring(shapely.geometry.polygon.orient(SUN,1).exterior.coords)}
  if lv==1:J['put']={'wells':[[43,187,.1],[109,196,.05]]}
  if lv==10:
    J['own']={k:ring(shapely.geometry.polygon.orient(q.simplify(.5),1).exterior.coords) for k,n in AVIARY.items() for p,q in B if p['names']==n};J['put']=dict(beasts=[-3962,4456],pads=[[-3962,4456,11]])
  if lv==9:J['put']=dict(tower=[-552,376],second=[-540,390],lion=[-526,386,1.35],net=[-533,399],ball=[-531,377],omega=[[-524,411],[-515,413]],bell=[-557,242,.3], # the playground inside its two mapped areas
    pads=[[-550,377,9],[-538,366,8],[-540,389,8.5],[-526,386,7],[-531,401,7.5],[-519,411,7]],
    sails=[[[-546,366,8.4],[-535,361,6.4],[-536,372,7.4]],[[-559,383,6.6],[-549,390,8.6],[-547,381,6.4]],[[-534,381,7.4],[-523,376,6.2],[-522,392,8.2]],[[-537,405,6.4],[-526,404,8.4],[-528,415,6.2]]])
  if lv==2:
    ccw=lambda c:shapely.geometry.polygon.orient(Polygon(c),1).exterior.coords
    fort=next(q for p,q in B if p['names']=='מגדל דוד' and q.area>3000);zion=next(q for p,q in B if q.contains(Point(1612,1320)))
    J['own']=dict(citadel=ring(ccw(fort.exterior.coords)),court=ring(ccw(fort.interiors[0].coords)),
      keep=ring(ccw([(1484,925),(1489,926),(1498,921),(1503,932),(1504,939),(1491,944),(1477,945),(1473,938),(1477,922)])))
    pts=lambda c:[[round(x,1),round(z,1)] for x,z in list(ccw(c))[:-1]]
    J['put']=dict(gate=dict(line=pts(zion.exterior.coords),face=[1612.5,1326.6,-.32]),abbey=ABBEY,tops=dict(citadel=-1.3,gate=-3.3), # tops are measured from the path of the cat
      corner=[[pts([(1429,920),(1420,932),(1436,944),(1444,944),(1440,926)]),5],[pts([(1446,1008),(1462,1011),(1472,999),(1476,990),(1470,988),(1460,1006)]),4.5]]+[[pts(q.exterior.coords),4] for p,q in B if q.centroid.within(box(1433,935,1477,1006)) and q.area<900 and q.area>60]+[[pts([(1597.5,1317.6),(1604.5,1317.6),(1604.5,1323.4),(1597.5,1323)]),-4.5]],away=[[1421,965,1441,1030],[1600,1305,1626,1323.5]])
  if lv==8:
    J['own']=dict(synagogue=ring(shapely.geometry.polygon.orient(HECHT.simplify(.4),1).exterior.coords));J['put']={}
  if lv==5:
    row=next(q for p,q in B if q.contains(Point(1160.5,1530)));J['own']={};J['lawn']=1
    J['put']=dict(row=[[round(x,1),round(z,1)] for x,z in list(shapely.geometry.polygon.orient(row.simplify(.5),1).exterior.coords)[:-1]],top=-12,away=[[1150,1484,1160,1508],[1156,1575,1165,1590]],lions=[1118,1663],pads=[[1118,1663,8]])
  if lv==4:J['own']={k:ring(shapely.geometry.polygon.orient(q,1).exterior.coords) for k,n in JAFFA.items() for p,q in B if p['names']==n};J['palms']=[ring(q.exterior.coords) for p,q in use+land if p['names']=='רחבת הדקלים'][0]
  if lv==4:J['tracks']=[I(t) for t in TR]
  if lv in(0,4):J['rail']=[ring(list(s.coords)+[(0,0)]) for s,p in jf if s.geom_type=='LineString' and s.intersects(area)]
  json.dump(J,open(OUT+f'c{lv}.json','w'),ensure_ascii=False,separators=(',',':'));print(lv,round(ln.length),len(out),'trees',len(tr),'cars',len(cars)//3,os.path.getsize(OUT+f'c{lv}.json'),os.path.getsize(OUT+f'gr{lv}.webp'))
if sys.argv[1:]:sys.exit()
# all around: every larger building of the city as a plain block
far=[]
R=random.Random(9)
for r in json.load(open('wide_building.json')):
  g=transform(f,shape(r['g']));p=r['p'];a=g.area;n=p['num_floors'];big=(n or 0)>7 or (p['height'] or 0)>28
  if a<(150 if -1200<g.centroid.x<3300 and -1500<g.centroid.y<2600 else 330) and not big:continue
  if p['names'] and ('الصخرة' in p['names'] or 'החורבה' in p['names']):continue
  c=list(g.minimum_rotated_rectangle.exterior.coords);w=math.dist(c[0],c[1]);l=math.dist(c[1],c[2]);s=math.sqrt(a/max(1,w*l));yaw=math.atan2(c[1][1]-c[0][1],c[1][0]-c[0][0]);h=p['height'] or (n*3.1+1 if n else R.choice([7,10,10,13,13,16]))
  far.append([round(g.centroid.x),round(g.centroid.y),min(255,round(w*s)),min(255,round(l*s)),round(h),round(yaw*100)])
far=far[:];np.array(far,np.int16).tofile(OUT+'far.bin');print('far',len(far))
a=np.load('near.npy');b=np.load('far.npy');c=ll(O[0]+800/94630,O[1]-500/110900)
np.concatenate([np.round(a*10-7000).astype(np.int16).ravel(),np.round(b*10-7000).astype(np.int16).ravel()]).tofile(OUT+'dem.bin')
walls=[ring(list(g.coords)+[(0,0)]) for p,g in inf if p['class']=='city_wall' and g.geom_type=='LineString']
br=[ring(list(g.coords)+[(0,0)]) for p,g in inf if p['names']=='גשר המיתרים']
P=lambda lo,la:[round(v) for v in ll(lo,la)]
json.dump({'near':[round(c[0]),round(c[1]),2000,201],'far':[0,0,12000,161],'walls':walls,'bridge':br,'at':{'rock':P(35.23543,31.77805),'aqsa':P(35.23577,31.77613),'hurva':[1769,1050],'sepulchre':P(35.22985,31.77845),'dormition':P(35.22915,31.77215),'minaret':P(35.22775,31.77583),'phasael':P(35.22845,31.77640),'ascension':P(35.24560,31.77800),'augusta':P(35.25140,31.78680),'scopus':P(35.24330,31.79270),'ymca':P(35.22290,31.77445)}},open(OUT+'all.json','w'),separators=(',',':'))
