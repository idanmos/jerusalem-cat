# Models for the roofs of Jerusalem, built, bevelled and shaded in Blender, and saved light for three.js
import bpy, bmesh, math, json, struct, base64, sys, os
from mathutils import Vector, Matrix
pi=math.pi; parts=[]
def G(x,y,z): return Vector((x,-z,y))           # game axes (y up) to Blender axes (z up)
def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True); parts.clear()
def lin(h): return [((c/255+.055)/1.055)**2.4 if c>10 else c/255/12.92 for c in((h>>16)&255,(h>>8)&255,h&255)]
def done(o,mat,col,bevel=0,seg=2,smooth=True,sub=0,ang=35):
    o['m']=mat; o['c']=lin(col)
    if bevel:
        m=o.modifiers.new('b','BEVEL'); m.width=bevel; m.segments=seg; m.limit_method='ANGLE'; m.angle_limit=math.radians(30); m.harden_normals=False
    if sub:
        m=o.modifiers.new('s','SUBSURF'); m.levels=sub
    bpy.context.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    if smooth: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(ang))
    parts.append(o); return o
def cube(x,y,z,w,h,d,mat,col,rx=0,ry=0,bevel=.012,seg=2):
    bpy.ops.mesh.primitive_cube_add(size=1); o=bpy.context.object
    o.data.transform(Matrix.Diagonal((w,d,h,1))); o.data.transform(Matrix.Translation(G(x,y,z))@Matrix.Rotation(ry,4,'Z')@Matrix.Rotation(rx,4,'X')); return done(o,mat,col,bevel,seg)
def tube(pts,r,mat,col,n=8):
    c=bpy.data.curves.new('t','CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=max(0,n//4-1); c.use_fill_caps=True; c.resolution_u=5
    s=c.splines.new('BEZIER'); s.bezier_points.add(len(pts)-1)
    for b,p in zip(s.bezier_points,pts): b.co=G(*p); b.handle_left_type=b.handle_right_type='AUTO' if len(pts)>2 else 'VECTOR'
    o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.convert(target='MESH'); return done(bpy.context.object,mat,col)
def lathe(prof,n,mat,col,M=Matrix(),ang=40,wob=0):
    bm=bmesh.new(); rings=[]
    for r,y in prof:
        rings.append([bm.verts.new(M@Vector((r*math.cos(a)*(1+wob*math.sin(3*a+y*5)),r*math.sin(a)*(1+wob*math.cos(2*a+y*3)),y))) for a in[2*pi*i/n for i in range(n)]] if r>1e-4 else [bm.verts.new(M@Vector((0,0,y)))])
    for a,b in zip(rings,rings[1:]):
        for i in range(n):
            j=(i+1)%n; q=[a[i%len(a)],a[j%len(a)],b[j%len(b)],b[i%len(b)]]; u=[]
            [u.append(v) for v in q if v not in u]
            if len(u)>2: bm.faces.new(u)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new('l'); bm.to_mesh(me); o=bpy.data.objects.new('l',me); bpy.context.collection.objects.link(o); return done(o,mat,col,ang=ang)
X=Matrix.Rotation(pi/2,4,'Y')
STEEL=0x9aa1a5; WHITE=0xf4f5f2
def boiler():
    T=Matrix.Translation(G(0,1.44,-.45))@X
    lathe([(0,-.70),(.12,-.695),(.22,-.67),(.285,-.62),(.3,-.57),(.3,.57),(.285,.62),(.22,.67),(.12,.695),(0,.70)],28,'paint',WHITE,T)
    for s in(-.42,.42): lathe([(.301,s-.03),(.309,s-.025),(.309,s+.025),(.301,s+.03)],28,'bronze',0xb9bfc2,T)
    for s in(-1,1):
        lathe([(0,s*.70),(.045,s*.70),(.045,s*.74),(0,s*.745)],10,'plain',0x2b2f33,T)
        cube(s*.42,.62,-.62,.045,1.2,.045,'bronze',STEEL,bevel=.006,seg=1); cube(s*.42,.62,-.28,.045,1.2,.045,'bronze',STEEL,bevel=.006,seg=1); cube(s*.42,1.14,-.45,.05,.04,.42,'bronze',STEEL,bevel=.006,seg=1); cube(s*.42,.03,.26,.045,.045,1.85,'bronze',STEEL,bevel=.006,seg=1)
        cube(s*.42,.17,1.05,.04,.3,.04,'bronze',STEEL,bevel=0)
        tube([(s*.42,.08,-.6),(s*.42,1.05,-.3)],.012,'bronze',STEEL,6)
    rx=.62; ax=lambda u,v,w:(u, .78+v*math.cos(rx)*0+w*math.cos(rx)-v*math.sin(rx), .40+v*math.cos(rx)+w*math.sin(rx))
    cube(*ax(0,0,0),1.12,.085,1.78,'bronze',0xb4babd,rx=rx,bevel=.014)
    cube(*ax(0,0,.046),1.03,.006,1.69,'bronze',0x0c1626,rx=rx,bevel=0)
    for i in range(-4,5): cube(*ax(i*.114,0,.051),.012,.006,1.66,'bronze',0x3c4d68,rx=rx,bevel=0)
    for v in(-.83,.83): tube([ax(-.6,v,.0),ax(.6,v,.0)],.02,'bronze',0xb06a38,8)
    tube([ax(.6,-.83,0),(.70,1.15,-.42),(.66,1.32,-.45)],.017,'plain',0x24282b); tube([ax(.6,.83,0),(.68,.12,.9),(.7,.1,0),(.7,.5,-.5),(.64,1.22,-.45)],.017,'plain',0x24282b)
    tube([(-.3,1.72,-.45),(-.3,1.86,-.45),(-.3,1.9,-.5)],.014,'bronze',0xb06a38,6); tube([(-.72,1.44,-.45),(-.82,1.3,-.5),(-.84,.4,-.62),(-.84,.02,-.8)],.014,'plain',0x24282b,6)
def ac():
    cube(0,.44,0,.92,.7,.34,'paint',0xe9ebe7,bevel=.028,seg=3); cube(0,.115,0,.93,.05,.35,'plain',0xc9ccc8,bevel=.01)
    F=Matrix.Translation(G(-.13,.45,.172))@Matrix.Rotation(pi/2,4,'X')
    lathe([(.29,0),(.29,.012),(.275,.014),(.272,-.05),(.0,-.052)],24,'plain',0x15181a,F)
    for i in range(3):
        a=i*2*pi/3; o=cube(0,0,0,.2,.012,.13,'plain',0x2d3337,rx=.5,bevel=0); o.data.transform(Matrix.Translation(G(.135,0,0))); o.data.transform(F@Matrix.Rotation(a,4,'Z')@Matrix.Translation((0,0,-.028)))
    for r in(.05,.1,.15,.2,.25): 
        bpy.ops.mesh.primitive_torus_add(major_radius=r,minor_radius=.005,major_segments=20,minor_segments=3); o=bpy.context.object; o.data.transform(F@Matrix.Translation((0,0,.012))); done(o,'plain',0xd7dad6)
    for i in range(4):
        o=cube(0,0,0,.53,.006,.006,'plain',0xd7dad6,bevel=0); o.data.transform(F@Matrix.Rotation(i*pi/4,4,'Z')@Matrix.Translation((0,0,.014)))
    for i in range(9): cube(.33,.2+i*.055,.172,.17,.018,.012,'plain',0xbfc3bf,rx=.5,bevel=0)
    for s in(-1,1): cube(s*.32,.045,0,.07,.09,.42,'plain',0x53595c,bevel=.01,seg=1); cube(s*.462,.5,.0,.012,.12,.1,'plain',0xb8bcb8,bevel=.004,seg=1)
    tube([(.47,.3,.05),(.56,.28,.05),(.6,.1,.0),(.62,.02,-.3)],.02,'plain',0xdedcd2); tube([(.47,.36,.0),(.6,.34,.0),(.65,.1,-.06),(.68,.02,-.3)],.014,'plain',0xdedcd2)
def dish():
    D=Matrix.Translation(G(0,1.12,-.12))@Matrix.Rotation(pi/2-.55,4,'X'); f=.36
    pr=[(r,r*r/(4*f)) for r in[0,.08,.18,.28,.38,.46,.52]]
    lathe(pr+[(.535,pr[-1][1]+.004),(.535,pr[-1][1]-.014)]+[(r,y-.018) for r,y in pr[:-1][::-1]],36,'plain',0xe3e5e1,D)
    tube([(0,0,-.3),(0,1.02,-.3)],.028,'bronze',STEEL,8); tube([(0,1.0,-.3),(0,1.1,-.17)],.022,'bronze',STEEL,8); cube(0,1.03,-.24,.13,.16,.12,'bronze',STEEL,bevel=.012); lathe([(0,0),(.16,0),(.16,.015),(.03,.03)],16,'bronze',STEEL,Matrix.Translation(G(0,0,-.3)))
    lo=D@Vector((0,-.5,.17)); fo=D@Vector((0,-.02,.42)); g=lambda v:(v.x,v.z,-v.y); tube([g(lo),g(fo)],.012,'bronze',STEEL,6)
    L=Matrix.Translation(fo)@Matrix.Rotation(pi/2-.55,4,'X'); lathe([(0,-.09),(.04,-.088),(.045,-.03),(.028,-.02),(.028,.05),(0,.055)],14,'plain',0xd9dad4,L)
    tube([g(fo),(0,.95,.1),(.03,.8,-.27),(.03,.1,-.28),(.25,.01,-.4)],.007,'plain',0x1d2022,4)
def tank():  # the black water barrel of so many roofs
    p=[(0,0),(.5,0),(.54,.03)]
    for i in range(5): y=.1+i*.21; p+=[(.55,y),(.575,y+.03),(.575,y+.1),(.55,y+.13)]
    p+=[(.54,1.18),(.44,1.3),(.24,1.36),(.24,1.41),(.22,1.43),(0,1.435)]
    lathe([(r,y+.32) for r,y in p],32,'plain',0x25282b,ang=50)
    for s in(-1,1): cube(s*.32,.15,0,.12,.3,1.05,'plain',0xb9b2a4,bevel=.015)
    tube([(.5,.42,.2),(.68,.42,.24),(.72,.3,.24),(.72,.02,.3)],.018,'bronze',STEEL,8)
def chair():  # the white plastic chair of every Israeli balcony
    c=0xf1f1ec
    cube(0,.43,0,.46,.035,.44,'paint',c,bevel=.016,seg=3); cube(0,.405,-.215,.44,.05,.02,'paint',c,bevel=.008)
    for s in(-1,1):
        for z,t in((-.2,.06),(.2,-.1)): o=cube(s*.21,.21,z,.05,.43,.045,'paint',c,rx=t,bevel=.012)
        tube([(s*.25,.42,-.2),(s*.265,.6,-.2),(s*.265,.66,-.12),(s*.255,.66,.1),(s*.235,.68,.24)],.021,'paint',c,8)
    for i in range(5): cube((i-2)*.085,.66,.265,.05,.42,.02,'paint',c,rx=-.18,bevel=.008)
    cube(0,.88,.305,.45,.09,.03,'paint',c,rx=-.18,bevel=.014,seg=3); cube(0,.47,.22,.45,.06,.03,'paint',c,rx=-.18,bevel=.012)
def gas():  # a cooking gas bottle
    lathe([(0,.03),(.15,.03),(.15,0),(.165,0),(.165,.07),(.19,.12),(.2,.2),(.2,.68),(.19,.75),(.15,.82),(.08,.855),(.05,.86),(.05,.88),(0,.88)],28,'paint',0x9aa0a2)
    lathe([(.201,.44),(.204,.442),(.204,.462),(.201,.464)],28,'paint',0x84898b); lathe([(0,.86),(.028,.86),(.028,.93),(.02,.94),(0,.94)],12,'bronze',0xb98a3c); cube(0,.95,0,.09,.018,.03,'bronze',0xb98a3c,bevel=.004); tube([(.02,.91,0),(.1,.91,.02),(.24,.7,.1),(.25,.2,.14),(.33,.02,.24)],.012,'plain',0xd8621c,6)
    for i in range(3): a=i*2.094+.4; tube([(.13*math.cos(a),.83,.13*math.sin(a)),(.13*math.cos(a),.98,.13*math.sin(a))],.011,'bronze',0x8b9193,6)
    bpy.ops.mesh.primitive_torus_add(major_radius=.13,minor_radius=.013,major_segments=24,minor_segments=6); o=bpy.context.object; o.data.transform(Matrix.Translation((0,0,.98))); done(o,'bronze',0x8b9193)
def crate():  # a plastic crate from the market
    c=0x1f7a4c
    cube(0,.02,0,.56,.03,.38,'plain',c,bevel=.006,seg=1)
    for y,h in((.05,.05),(.13,.04),(.2,.04),(.29,.055)):
        for s in(-1,1): cube(s*.275,y,0,.018,h,.38,'plain',c,bevel=.005,seg=1); cube(0,y,s*.185,.56,h,.018,'plain',c,bevel=.005,seg=1)
    for i in range(7):
        for s in(-1,1): cube((i-3)*.088,.16,s*.185,.022,.29,.014,'plain',c,bevel=0)
    for i in range(5):
        for s in(-1,1): cube(s*.275,.16,(i-2)*.088,.014,.29,.022,'plain',c,bevel=0)
    for i in range(5):
        for j in range(3):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=8,radius=.056); o=bpy.context.object; o.data.transform(Matrix.Translation(G((i-2)*.104+.01*((j*7+i)%3-1),.26+.02*((i*5+j*3)%3),(j-1)*.108))); done(o,'fruit2',[0xf08a1c,0xf29a2a,0xe97f16][(i+j)%3],ang=180)
def car():
    # half of a small family car, as a cage that Blender rounds
    S=[(-2.02,.45,.62,.70,.60,.70),(-1.86,.34,.80,.80,.70,.80),(-1.2,.28,.90,.86,.76,.90),(-.72,.27,.96,.87,.78,.97),(-.1,.27,.98,.88,.60,1.40),(.45,.27,.98,.88,.60,1.47),(1.05,.27,.99,.88,.59,1.43),(1.62,.3,1.0,.86,.66,1.06),(1.9,.38,.92,.80,.68,.98),(1.98,.5,.8,.74,.62,.86)]
    bm=bmesh.new(); R=[]
    for z,y0,yb,w,wt,yt in S: R.append([bm.verts.new(G(*p)) for p in[(0,y0,z),(w*.92,y0,z),(w,(y0+yb)/2,z),(w*.985,yb,z),(wt,yt-.03,z),(0,yt+.02,z)]])
    F={}
    for i,(a,b) in enumerate(zip(R,R[1:])):
        for j in range(5): F[bm.faces.new([a[j],a[j+1],b[j+1],b[j]])]=(i,j)
    bm.faces.new(R[0]); bm.faces.new(R[-1]); cr=bm.edges.layers.float.new('crease_edge')
    for a in R: 
        for b in R:
            e=a is not b and bm.edges.get((a[3],b[3]))
            if e: e[cr]=.55
    for i in(3,4,6,7): 
        for j in(3,4):
            e=bm.edges.get((R[i][j],R[i][j+1])); 
            if e: e[cr]=.6
    g=[ f for f,(i,j) in F.items() if (j==3 and 3<=i<=6) or (j==4 and i in(3,6))]
    for f in bm.faces: f.material_index=1 if f in g else 0
    ret=bmesh.ops.mirror(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],axis='X',merge_dist=.002); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new('car'); bm.to_mesh(me); me.materials.append(bpy.data.materials.new('body')); me.materials.append(bpy.data.materials.new('glass')); o=bpy.data.objects.new('car',me); bpy.context.collection.objects.link(o); done(o,'body',0xffffff,sub=2,ang=50); o['g']=1
    for s in(-1,1):
        for z in(-1.28,1.3):
            W=Matrix.Translation(G(s*.8,.32,z))@Matrix.Rotation(s*pi/2,4,'Y'); lathe([(0,-.1),(.3,-.1),(.325,-.07),(.325,.07),(.3,.1),(.21,.1),(.2,.075),(.06,.085),(0,.09)],22,'body',0x101112,W); lathe([(.2,.077),(.12,.097),(.0,.1)],10,'body',0x9b9fa2,W)
        cube(s*.55,.68,-1.93,.3,.12,.1,'body',0xfff6e0,bevel=.03); cube(s*.6,.8,1.93,.24,.16,.08,'body',0x7a0c0a,bevel=.03); cube(s*.93,.98,-.62,.14,.11,.08,'body',0x15181a,bevel=.03)
    cube(0,.5,-1.99,1.1,.14,.06,'body',0x111315,bevel=.02); cube(0,.52,-2.03,.5,.11,.02,'body',0xe8c22a,bevel=0); cube(0,.62,1.97,.5,.11,.03,'body',0xe8c22a,bevel=0)
# ---------- people: every part is named limb_paint, and the game moves the limbs and picks the paints ----------
# limbs: 0 trunk, 1 head, 2/3 left arm, 4/5 right arm, 6/7 left leg, 8/9 right leg. The person looks to -z and stands 1.74 m tall
def loft(rings,limb,paint,shade=0xffffff,n=12,sub=0,x=0):
    bm=bmesh.new(); R=[[bm.verts.new(G(x+cx+rx*math.copysign(abs(math.cos(a))**.86,math.cos(a)),y,cz+rz*math.copysign(abs(math.sin(a))**.86,math.sin(a)))) for a in[2*pi*i/n for i in range(n)]] for y,cx,cz,rx,rz in rings]
    for a,b in zip(R,R[1:]):
        for i in range(n): bm.faces.new([a[i],a[(i+1)%n],b[(i+1)%n],b[i]])
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new('l'); bm.to_mesh(me); o=bpy.data.objects.new('l',me); bpy.context.collection.objects.link(o); return done(o,f'{limb}_{paint}',shade,sub=sub,ang=70)
def ball(x,y,z,rx,ry,rz,limb,paint,shade=0xffffff,n=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=n,ring_count=max(5,n*2//3),radius=1); o=bpy.context.object; o.data.transform(Matrix.Diagonal((rx,rz,ry,1))); o.data.transform(Matrix.Translation(G(x,y,z))); return done(o,f'{limb}_{paint}',shade,ang=180)
def person():
    loft([(.86,0,.0,.15,.1),(.92,0,.005,.172,.118),(1.0,0,0,.163,.112),(1.12,0,-.005,.156,.108),(1.26,0,-.008,.172,.12),(1.34,0,0,.178,.114),(1.4,0,.004,.17,.098),(1.435,0,.006,.138,.084),(1.462,0,.008,.095,.07),(1.485,0,.008,.062,.06)],0,'top',n=16)
    loft([(.8,0,.004,.15,.1),(.88,0,.004,.17,.116),(.94,0,.004,.166,.114)],0,'low',n=14)
    loft([(1.44,0,.008,.058,.056),(1.56,0,.0,.05,.052)],0,'skin',n=10)
    loft([(1.515,0,-.03,.024,.03),(1.53,0,-.026,.044,.052),(1.565,0,-.014,.06,.076),(1.61,0,-.004,.071,.09),(1.655,0,0,.076,.096),(1.7,0,.004,.072,.09),(1.735,0,.008,.05,.066),(1.752,0,.01,.018,.024)],1,'skin',n=14)
    loft([(1.585,0,-.105,.015,.012),(1.6,0,-.108,.014,.016),(1.645,0,-.094,.008,.01)],1,'skin',n=6)
    for s in(-1,1):
        ball(s*.077,1.625,.008,.012,.03,.019,1,'skin',n=6); ball(s*.03,1.647,-.088,.012,.008,.008,1,'fix',0x1c1512,6); loft([(1.663,s*.031,-.092,.018,.006),(1.669,s*.031,-.092,.017,.005)],1,'hair',n=6)
        U,L=(2,3) if s<0 else(4,5)
        loft([(1.437,s*.15,.004,.022,.032),(1.422,s*.17,.004,.04,.046),(1.385,s*.187,.004,.046,.051),(1.32,s*.199,.004,.045,.05),(1.22,s*.21,.004,.042,.046),(1.12,s*.219,.004,.04,.043),(1.085,s*.221,.004,.037,.04)],U,'top',n=10)
        loft([(1.15,s*.221,.004,.034,.037),(1.08,s*.222,0,.037,.04),(.96,s*.226,-.008,.033,.035),(.885,s*.228,-.012,.029,.032)],L,'sleeve',n=8)
        loft([(.92,s*.227,-.01,.021,.025),(.84,s*.228,-.018,.021,.041),(.78,s*.226,-.022,.019,.036),(.735,s*.222,-.022,.011,.022)],L,'skin',n=8)
        U,L=(6,7) if s<0 else(8,9)
        loft([(.93,s*.088,.004,.07,.09),(.86,s*.092,.004,.086,.098),(.7,s*.094,0,.074,.084),(.54,s*.095,-.002,.058,.066),(.47,s*.095,0,.052,.058)],U,'low',n=12)
        loft([(.55,s*.095,0,.054,.06),(.46,s*.095,.004,.056,.064),(.34,s*.096,.012,.053,.06),(.14,s*.097,.008,.046,.052),(.075,s*.097,.004,.05,.058)],L,'low',n=10)
        loft([(0,s*.1,-.035,.044,.125),(.03,s*.1,-.035,.05,.134),(.06,s*.1,-.022,.046,.114),(.1,s*.099,.008,.038,.062)],L,'shoe',n=12)
def short_hair(): loft([(1.565,0,.05,.05,.05),(1.61,0,.032,.074,.076),(1.665,0,.02,.083,.09),(1.71,0,.004,.081,.1),(1.75,0,.004,.062,.08),(1.775,0,.008,.024,.032)],1,'hair',n=14)
def long_hair(): loft([(1.36,0,.085,.07,.024),(1.42,0,.082,.092,.036),(1.52,0,.06,.088,.05),(1.61,0,.034,.086,.078),(1.67,0,.018,.087,.094),(1.715,0,.004,.083,.102),(1.757,0,.004,.062,.08),(1.782,0,.008,.024,.032)],1,'hair',n=14)
def skirt(): loft([(.36,0,.004,.235,.2),(.4,0,.004,.235,.2),(.62,0,.004,.215,.17),(.84,0,.004,.19,.135),(.99,0,.0,.167,.116)],0,'low',n=18)
def apron(): loft([(.6,0,-.012,.17,.118),(.62,0,-.012,.172,.12),(.9,0,-.012,.166,.12),(1.05,0,-.012,.15,.112),(1.3,0,-.014,.1,.122),(1.32,0,-.014,.095,.12)],0,'extra',n=16)
def brim_hat(): loft([(1.7,0,.004,.155,.17),(1.708,0,.004,.165,.18),(1.716,0,.004,.155,.17),(1.722,0,.004,.09,.105),(1.79,0,.004,.083,.098),(1.822,0,.004,.07,.085),(1.826,0,.004,.03,.04)],1,'extra',n=18)
def kippa(): loft([(1.742,0,.03,.056,.056),(1.765,0,.026,.048,.048),(1.782,0,.022,.02,.02)],1,'extra',n=12)
def shopping():
    cube(.226,.5,-.02,.12,.34,.27,'5_extra',0xffffff,bevel=.03,seg=2)
    for z in(-.09,.05): tube([(.226,.66,z),(.226,.74,-.022)],.006,'5_extra',0xffffff,4)
def backpack(): cube(0,1.2,.19,.27,.4,.15,'0_extra',0xffffff,bevel=.05,seg=3); cube(0,1.1,.275,.2,.17,.05,'0_extra',0xd0d0d0,bevel=.02,seg=2)
# ---------- the mountain gazelle: stands 0.66 m at the shoulder and looks to -z ----------
# limbs: 0 body, 1 neck, 2 head, then upper and lower: 3/4 and 5/6 front left and right, 7/8 and 9/10 hind left and right, 11 tail
def path(rings,limb,paint,shade=0xffffff,n=12,sub=0,x=0):
    """a skin over ellipses along a line in the y z plane: (y, z, half width, half height, x)"""
    P=[Vector((r[0],r[1])) for r in rings]; bm=bmesh.new(); R=[]
    for i,r in enumerate(rings):
        t=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); u=Vector((-t.y,t.x)); X=x+(r[4] if len(r)>4 else 0)
        R.append([bm.verts.new(G(X+r[2]*math.cos(a),r[0]+u.x*r[3]*math.sin(a),r[1]+u.y*r[3]*math.sin(a))) for a in[2*pi*k/n for k in range(n)]])
    for a,b in zip(R,R[1:]):
        for i in range(n): bm.faces.new([a[i],a[(i+1)%n],b[(i+1)%n],b[i]])
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new('l'); bm.to_mesh(me); o=bpy.data.objects.new('l',me); bpy.context.collection.objects.link(o); return done(o,f'{limb}_{paint}',shade,sub=sub,ang=180)
def gazelle():
    path([(.565,.425,.03,.045),(.575,.40,.075,.1),(.58,.33,.108,.13),(.572,.22,.108,.127),(.552,.08,.11,.13),(.542,-.06,.112,.138),(.553,-.18,.103,.135),(.575,-.28,.082,.115),(.595,-.34,.05,.07)],0,'coat',n=18,sub=1)
    path([(.47,-.2,.05,.06),(.52,-.255,.074,.1),(.6,-.315,.068,.092),(.72,-.375,.05,.064),(.83,-.425,.041,.05),(.93,-.465,.038,.045),(.965,-.475,.024,.028)],1,'coat',n=14,sub=1)
    path([(.955,-.425,.028,.034),(.963,-.45,.047,.053),(.957,-.5,.051,.056),(.935,-.55,.04,.045),(.908,-.605,.027,.031),(.893,-.64,.021,.024),(.886,-.654,.012,.013)],2,'face',n=14,sub=1)
    path([(.893,-.652,.012,.01),(.887,-.663,.012,.009),(.881,-.668,.006,.005)],2,'dark',n=8)
    for s in(-1,1):
        ball(s*.0455,.95,-.527,.009,.014,.015,2,'dark',n=8)
        path([(.985,-.455,.011,.009,s*.035),(1.02,-.445,.02,.009,s*.065),(1.06,-.432,.024,.008,s*.093),(1.1,-.42,.015,.006,s*.115),(1.122,-.414,.003,.003,s*.125)],2,'ear',n=8)
        U,L=(3,4) if s<0 else(5,6)
        path([(.668,-.255,.008,.018,-s*.028),(.655,-.258,.02,.046,-s*.02),(.625,-.264,.031,.064,-s*.008),(.585,-.268,.037,.07),(.52,-.268,.042,.064),(.43,-.262,.032,.044),(.35,-.262,.021,.027),(.31,-.264,.017,.021)],U,'leg',n=10,x=s*.068)
        path([(.335,-.263,.017,.021),(.3,-.265,.0165,.02),(.25,-.262,.0115,.014),(.1,-.262,.0105,.0125),(.06,-.264,.0135,.016),(.035,-.274,.0125,.015)],L,'leg',n=8,x=s*.068)
        path([(.04,-.275,.013,.016),(.02,-.283,.0145,.021),(0,-.288,.016,.024)],L,'dark',n=8,x=s*.068)
        U,L=(7,8) if s<0 else(9,10)
        path([(.682,.27,.01,.025,-s*.03),(.67,.275,.027,.062,-s*.02),(.64,.288,.041,.088,-s*.008),(.6,.3,.05,.1),(.55,.31,.056,.105),(.46,.3,.046,.077),(.38,.315,.028,.043),(.33,.345,.0185,.027),(.305,.362,.0165,.024)],U,'leg',n=12,x=s*.066)
        path([(.33,.35,.0165,.024),(.3,.364,.016,.022),(.25,.355,.012,.0155),(.1,.335,.0108,.013),(.06,.33,.0135,.016),(.035,.32,.0125,.015)],L,'leg',n=8,x=s*.066)
        path([(.04,.319,.013,.016),(.02,.311,.0145,.021),(0,.306,.016,.024)],L,'dark',n=8,x=s*.066)
    path([(.64,.41,.018,.014),(.6,.437,.021,.013),(.53,.445,.018,.012),(.47,.44,.007,.006)],11,'dark',n=8)
def horns():
    for s in(-1,1):
        pts=[(.985,-.478,.0135),(1.03,-.462,.0135),(1.08,-.435,.0125),(1.13,-.41,.011),(1.175,-.4,.009),(1.215,-.405,.006),(1.245,-.418,.002)]; R=[]
        for i,(y,z,r) in enumerate(pts):
            R.append((y,z,r,r*1.15,s*(.022+.02*math.sin(i/6*pi*.8)+i*.002)))
            if i<4: j=pts[i+1]; R+=[(y+(j[0]-y)*k,z+(j[1]-z)*k,(r+(j[2]-r)*k)*(1.14 if q%2 else .96),(r+(j[2]-r)*k)*1.15*(1.14 if q%2 else .96),s*(.022+.02*math.sin((i+k)/6*pi*.8)+(i+k)*.002)) for q,k in enumerate((.2,.4,.6,.8))]
        path(R,2,'horn',n=8)
# ---------- a Canaan dog, the dog of this land: 0.5 m at the shoulder, pricked ears, a curled tail ----------
def dog():
    path([(.40,.30,.03,.04),(.405,.28,.07,.08),(.407,.2,.088,.1),(.40,.08,.084,.098),(.388,-.04,.094,.12),(.387,-.14,.094,.125),(.40,-.21,.075,.105),(.41,-.25,.045,.06)],0,'coat',n=18,sub=1)
    path([(.36,-.16,.05,.07),(.42,-.21,.076,.098),(.49,-.25,.066,.082),(.55,-.28,.058,.068),(.585,-.295,.036,.042)],1,'coat',n=16,sub=1)
    path([(.468,-.237,.064,.08),(.476,-.242,.074,.09),(.494,-.252,.072,.088),(.502,-.257,.06,.076)],1,'collar',n=18)
    path([(.60,-.245,.028,.034),(.607,-.272,.062,.062),(.602,-.32,.067,.065),(.586,-.365,.05,.052),(.566,-.4,.033,.037),(.556,-.445,.027,.03),(.552,-.472,.018,.02)],2,'face',n=16,sub=1)
    ball(0,.567,-.474,.014,.012,.012,2,'dark',n=8)
    for s in(-1,1):
        ball(s*.037,.612,-.372,.008,.0095,.0095,2,'dark',n=8)
        path([(.635,-.298,.026,.013,s*.036),(.668,-.3,.022,.011,s*.046),(.7,-.301,.011,.007,s*.054),(.714,-.302,.002,.002,s*.057)],2,'ear',n=8)
        U,L=(3,4) if s<0 else(5,6)
        path([(.475,-.19,.008,.02,-s*.02),(.45,-.19,.028,.055,-s*.012),(.40,-.195,.036,.056),(.34,-.195,.03,.042),(.26,-.19,.022,.027),(.222,-.19,.0185,.021)],U,'leg',n=10,x=s*.056)
        path([(.245,-.19,.0185,.021),(.2,-.19,.0172,.02),(.08,-.19,.015,.017),(.045,-.193,.016,.02)],L,'leg',n=8,x=s*.056)
        path([(.05,-.195,.017,.02),(.03,-.203,.022,.032),(.008,-.208,.023,.035),(0,-.208,.02,.031)],L,'leg',n=8,x=s*.056)
        U,L=(7,8) if s<0 else(9,10)
        path([(.48,.21,.01,.02,-s*.02),(.458,.215,.03,.06,-s*.012),(.41,.225,.042,.075),(.36,.225,.04,.065),(.29,.217,.028,.042),(.24,.235,.02,.028),(.212,.25,.0165,.022)],U,'leg',n=12,x=s*.056)
        path([(.235,.24,.0165,.022),(.2,.26,.0155,.02),(.17,.262,.0142,.018),(.08,.24,.014,.016),(.045,.235,.015,.019)],L,'leg',n=8,x=s*.056)
        path([(.05,.234,.016,.019),(.03,.226,.021,.031),(.008,.221,.022,.034),(0,.221,.019,.03)],L,'leg',n=8,x=s*.056)
    path([(.44,.27,.02,.022),(.5,.325,.027,.03),(.56,.345,.034,.035),(.612,.315,.035,.035),(.628,.255,.028,.029),(.605,.21,.013,.014)],11,'coat',n=10,sub=1)
# ---------- the animals of the zoo. Same limbs; 12 is a trunk. Each looks to -z and is modelled at a size of its own (beasts.js scales it) ----------
def legs4(front,hind,x,paint='coat',foot='dark',n=12,spread=.35):
    """front and hind: rings (y,z,half width,half depth) of the upper leg, the lower leg and the foot"""
    for s in(-1,1):
        for rows,(U,L) in((front,(3,4) if s<0 else(5,6)),(hind,(7,8) if s<0 else(9,10))):
            for part,limb,p in zip(rows,(U,L,L),(paint,paint,foot)): path(part,limb,p,n=n,x=s*x)
def eyes(x,y,z,r):
    for s in(-1,1): ball(s*x,y,z,r*.6,r,r,2,'dark',n=8)
def ears(rings,x,paint='ear'):
    for s in(-1,1): path([(y,z,w,h,s*(x+o)) for y,z,w,h,o in rings],2,paint,n=8)
def elephant():
    path([(1.02,.66,.05,.08),(1.0,.61,.2,.27),(1.02,.45,.31,.38),(.99,.18,.37,.42),(.98,-.12,.36,.41),(1.03,-.36,.3,.38),(1.08,-.52,.2,.31),(1.1,-.6,.1,.2)],0,'coat',n=22,sub=1)
    path([(1.08,-.3,.18,.28),(1.12,-.46,.22,.3),(1.16,-.6,.2,.27),(1.18,-.68,.1,.16)],1,'coat',n=18,sub=1)
    path([(1.22,-.5,.08,.12),(1.24,-.58,.19,.24),(1.23,-.7,.215,.27),(1.14,-.84,.18,.24),(1.03,-.93,.125,.17),(.96,-.97,.07,.09)],2,'face',n=20,sub=1)
    path([(1.08,-.9,.09,.1),(.98,-.99,.098,.1),(.84,-1.05,.082,.082),(.68,-1.08,.066,.066),(.5,-1.09,.054,.054),(.34,-1.07,.045,.045),(.22,-1.03,.038,.036),(.17,-.99,.028,.02)],12,'coat',n=14,sub=1)
    ears([(1.4,-.62,.02,.02,0),(1.36,-.58,.022,.11,.03),(1.24,-.53,.022,.17,.075),(1.1,-.52,.02,.15,.085),(.98,-.55,.016,.09,.07),(.9,-.58,.008,.02,.05)],.185)
    eyes(.178,1.17,-.82,.018)
    legs4([[(1.12,-.38,.05,.1),(1.0,-.38,.13,.19),(.8,-.38,.135,.17),(.58,-.37,.115,.13),(.47,-.37,.105,.115)],[(.55,-.37,.105,.115),(.35,-.37,.1,.11),(.14,-.37,.105,.115),(.04,-.375,.122,.135)],[(.05,-.376,.122,.135),(0,-.378,.126,.14)]],
          [[(1.1,.42,.05,.12),(.98,.43,.13,.21),(.78,.42,.135,.19),(.58,.4,.112,.14),(.47,.42,.1,.115)],[(.55,.41,.1,.115),(.35,.44,.095,.105),(.14,.43,.1,.112),(.04,.42,.115,.13)],[(.05,.42,.115,.13),(0,.417,.12,.135)]],.2,n=14)
    path([(1.14,.63,.025,.025),(1.0,.7,.022,.02),(.75,.72,.016,.016),(.56,.71,.012,.012)],11,'coat',n=8); path([(.58,.71,.014,.016),(.5,.71,.022,.028),(.42,.7,.006,.008)],11,'dark',n=8)
def giraffe():
    path([(1.0,.36,.02,.05),(1.0,.31,.1,.14),(1.02,.18,.142,.185),(1.06,0,.15,.205),(1.12,-.16,.14,.21),(1.16,-.27,.1,.17),(1.17,-.33,.05,.09)],0,'coat',n=22,sub=1)
    path([(1.1,-.14,.07,.14),(1.2,-.25,.082,.145),(1.34,-.34,.068,.1),(1.52,-.42,.054,.076),(1.7,-.495,.047,.062),(1.86,-.56,.043,.055),(1.93,-.585,.025,.03)],1,'coat',n=16,sub=1)
    path([(1.24,-.18,.008,.03),(1.4,-.283,.012,.035),(1.6,-.375,.011,.032),(1.8,-.46,.01,.028),(1.92,-.51,.006,.014)],1,'mane',n=8)
    path([(1.95,-.53,.025,.035),(1.955,-.57,.053,.058),(1.935,-.63,.052,.055),(1.9,-.7,.038,.04),(1.862,-.775,.031,.03),(1.84,-.82,.029,.027),(1.83,-.84,.014,.013)],2,'face',n=16,sub=1)
    for s in(-1,1):
        path([(1.99,-.57,.013,.013,s*.025),(2.05,-.555,.0105,.0105,s*.03),(2.09,-.548,.012,.012,s*.032)],2,'face',n=8); ball(s*.032,2.1,-.546,.016,.016,.016,2,'dark',n=8)
    ears([(1.975,-.545,.012,.012,0),(1.985,-.535,.028,.012,.04),(1.99,-.525,.022,.009,.08),(1.99,-.52,.003,.003,.105)],.045)
    eyes(.05,1.945,-.625,.012)
    legs4([[(1.2,-.22,.02,.05),(1.05,-.22,.06,.1),(.88,-.215,.05,.07),(.7,-.21,.035,.042),(.56,-.21,.036,.04),(.52,-.21,.03,.034)],[(.56,-.21,.032,.036),(.5,-.21,.03,.034),(.35,-.21,.021,.024),(.12,-.21,.02,.023),(.06,-.213,.025,.028)],[(.07,-.215,.026,.03),(0,-.222,.034,.042)]],
          [[(1.08,.26,.02,.05),(.98,.27,.065,.11),(.82,.275,.055,.082),(.66,.29,.036,.046),(.54,.315,.032,.038),(.5,.32,.028,.032)],[(.55,.312,.03,.035),(.48,.318,.028,.032),(.33,.3,.02,.023),(.12,.285,.019,.022),(.06,.282,.024,.027)],[(.07,.28,.025,.029),(0,.274,.033,.041)]],.085,paint='leg')
    path([(1.08,.34,.014,.014),(.95,.4,.011,.011),(.72,.42,.008,.008)],11,'coat',n=8); path([(.74,.42,.01,.01),(.64,.42,.02,.022),(.5,.415,.005,.006)],11,'dark',n=8)
def zebra():
    path([(1.0,.55,.03,.06),(.98,.5,.14,.19),(.97,.36,.205,.255),(.93,.12,.215,.265),(.92,-.1,.2,.25),(.96,-.28,.16,.23),(1.0,-.38,.09,.15)],0,'coat',n=22,sub=1)
    path([(.96,-.2,.1,.18),(1.07,-.33,.1,.18),(1.2,-.44,.075,.135),(1.33,-.53,.062,.105),(1.4,-.575,.035,.05)],1,'coat',n=16,sub=1)
    path([(1.18,-.22,.012,.03),(1.3,-.33,.02,.06),(1.42,-.44,.02,.06),(1.5,-.53,.018,.045),(1.51,-.6,.01,.02)],1,'mane',n=8)
    path([(1.42,-.5,.035,.05),(1.41,-.57,.078,.095),(1.35,-.68,.076,.09),(1.26,-.8,.055,.065),(1.18,-.9,.046,.05),(1.13,-.96,.043,.044),(1.11,-.985,.02,.02)],2,'face',n=16,sub=1)
    ears([(1.46,-.535,.02,.014,0),(1.52,-.525,.033,.013,.01),(1.58,-.52,.026,.01,.02),(1.63,-.518,.004,.004,.025)],.045)
    eyes(.07,1.375,-.66,.017)
    legs4([[(1.06,-.27,.03,.07),(.92,-.27,.085,.13),(.76,-.265,.07,.09),(.58,-.26,.048,.055),(.47,-.26,.043,.05)],[(.51,-.26,.043,.05),(.4,-.26,.03,.035),(.2,-.26,.027,.031),(.12,-.263,.034,.038),(.06,-.275,.03,.034)],[(.07,-.274,.033,.037),(0,-.292,.046,.055)]],
          [[(1.08,.38,.03,.08),(.94,.4,.1,.17),(.78,.41,.09,.135),(.62,.42,.055,.072),(.5,.45,.042,.05)],[(.54,.44,.042,.05),(.42,.45,.032,.038),(.2,.42,.028,.032),(.12,.415,.034,.038),(.06,.405,.03,.034)],[(.07,.406,.033,.037),(0,.39,.045,.053)]],.115)
    path([(1.12,.52,.02,.02),(.98,.58,.018,.018),(.8,.6,.014,.014)],11,'coat',n=8); path([(.82,.6,.016,.016),(.68,.6,.03,.03),(.5,.59,.008,.008)],11,'dark',n=8)
def rhino():
    path([(1.0,.88,.05,.09),(.98,.82,.23,.3),(1.0,.6,.36,.42),(.95,.25,.42,.45),(.95,-.12,.4,.44),(1.06,-.4,.33,.44),(1.14,-.58,.2,.33),(1.14,-.66,.1,.2)],0,'coat',n=22,sub=1)
    path([(1.1,-.42,.2,.3),(1.04,-.62,.24,.3),(.96,-.8,.2,.24),(.94,-.88,.1,.13)],1,'coat',n=18,sub=1)
    path([(1.0,-.74,.08,.12),(.97,-.84,.165,.19),(.84,-1.0,.155,.18),(.68,-1.18,.115,.13),(.56,-1.32,.115,.105),(.5,-1.4,.105,.08),(.48,-1.43,.05,.04)],2,'face',n=18,sub=1)
    path([(.6,-1.3,.07,.09),(.74,-1.4,.052,.062),(.92,-1.47,.034,.04),(1.1,-1.49,.016,.018),(1.18,-1.485,.003,.003)],2,'horn',n=10); path([(.78,-1.12,.055,.07),(.88,-1.19,.04,.045),(.99,-1.23,.018,.02),(1.05,-1.24,.003,.003)],2,'horn',n=10)
    ears([(1.1,-.83,.03,.03,0),(1.17,-.82,.05,.025,.01),(1.25,-.815,.04,.018,.02),(1.31,-.81,.006,.006,.02)],.1)
    eyes(.135,.86,-1.03,.02)
    legs4([[(1.05,-.42,.05,.12),(.86,-.42,.15,.2),(.66,-.41,.135,.16),(.46,-.4,.11,.12),(.38,-.4,.1,.11)],[(.44,-.4,.1,.11),(.26,-.4,.09,.095),(.1,-.4,.1,.11),(.04,-.405,.115,.13)],[(.05,-.405,.115,.13),(0,-.408,.12,.138)]],
          [[(1.08,.6,.05,.14),(.9,.62,.16,.24),(.68,.62,.14,.18),(.48,.64,.1,.115),(.4,.66,.09,.1)],[(.46,.65,.09,.1),(.28,.66,.08,.09),(.1,.64,.095,.105),(.04,.635,.11,.122)],[(.05,.635,.11,.122),(0,.63,.115,.13)]],.215,n=14)
    path([(1.12,.88,.025,.025),(.95,.95,.02,.02),(.72,.95,.015,.02)],11,'coat',n=8)
def flamingo():
    path([(.83,.3,.006,.01),(.845,.22,.045,.035),(.86,.1,.085,.085),(.865,-.02,.095,.105),(.87,-.11,.066,.075),(.88,-.16,.03,.035)],0,'coat',n=16,sub=1)
    path([(.87,-.1,.045,.05),(.9,-.18,.034,.038),(.97,-.245,.023,.024),(1.07,-.25,.0185,.019),(1.17,-.21,.017,.0175),(1.27,-.19,.0165,.017),(1.36,-.215,.0165,.017),(1.395,-.25,.016,.016)],1,'coat',n=10,sub=1)
    path([(1.4,-.225,.012,.014),(1.402,-.255,.027,.03),(1.39,-.29,.024,.026),(1.375,-.31,.016,.018)],2,'face',n=12,sub=1)
    path([(1.38,-.302,.0165,.019),(1.362,-.335,.015,.017),(1.33,-.352,.0125,.013)],2,'ear',n=8); path([(1.335,-.35,.0128,.0135),(1.305,-.355,.009,.01),(1.29,-.35,.003,.004)],2,'dark',n=8)
    eyes(.0235,1.405,-.268,.005)
    for s in(-1,1):
        U,L=(3,4) if s<0 else(5,6)
        path([(.83,.0,.02,.03),(.74,.0,.014,.017),(.6,.012,.0095,.0095),(.43,.03,.011,.011)],U,'leg',n=8,x=s*.04); path([(.45,.03,.011,.011),(.38,.028,.0085,.0085),(.05,.0,.008,.008),(.02,-.005,.01,.012)],L,'leg',n=8,x=s*.04); path([(.022,.02,.008,.008),(.012,-.02,.026,.008),(.006,-.075,.034,.005)],L,'leg',n=8,x=s*.04)
BEASTS=(elephant,giraffe,zebra,rhino,flamingo)
DOGS=(dog,)
GAZELLES=(gazelle,horns)
PEOPLE=(person,short_hair,long_hair,skirt,apron,brim_hat,kippa,shopping,backpack)
def save(path):
    h=json.dumps(out,separators=(',',':')).encode(); h+=b' '*(-(4+len(h))%4); open(path,'w').write(base64.b64encode(struct.pack('>I',len(h))+h+bytes(blob)).decode()); print(path,os.path.getsize(path)//1024,'KB')
out={}; blob=bytearray()
def put(a,fmt,al=4):
    global blob
    while len(blob)%al: blob+=b'\0'
    o=len(blob); blob+=struct.pack('<%d%s'%(len(a),fmt),*a); return[o,len(a)]
def export(name,scale=8000):
    # soft shade in the corners, computed by Cycles and kept in the points of the model
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=48; sc.cycles.device='CPU'
    w=sc.world or bpy.data.worlds.new('w'); sc.world=w; w.light_settings.distance=.7
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.mesh.primitive_plane_add(size=8); floor=bpy.context.object; floor.select_set(False)
    for o in parts:
        o.data.color_attributes.new('ao','FLOAT_COLOR','POINT'); o.data.attributes.active_color_name='ao'
        if not o.data.materials: o.data.materials.append(bpy.data.materials.new('m'))
        o.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]; sc.render.bake.target='VERTEX_COLORS'
    bpy.ops.object.bake(type='AO')
    groups={}; tris=0
    for o in parts:
        me=o.data; me.calc_loop_triangles(); g=groups.setdefault(o['m'],{'p':[],'n':[],'c':[],'i':[],'k':{}}); base=list(o['c']); ao=me.color_attributes['ao'].data; nr=me.corner_normals
        for t in me.loop_triangles:
            gl=o.get('g') and me.materials[t.material_index].name.startswith('glass'); col=[.02,.024,.028] if gl else base
            for li in t.loops:
                v=me.vertices[me.loops[li].vertex_index]; n=nr[li].vector; a=.3+.7*min(1,ao[v.index].color[0]); P=(v.co.x,v.co.z,-v.co.y); N=(n.x,n.z,-n.y); C=[c*a for c in col]
                key=(*[round(x*1000) for x in P],*[round(x*40) for x in N],gl or 0,round(col[0]*200)); i=g['k'].get(key)
                if i is None: i=g['k'][key]=len(g['p'])//3; g['p']+=P; g['n']+=N; g['c']+=C
                g['i'].append(i)
            tris+=1
    q={}
    for m,g in groups.items(): q[m]={'p':put([max(-32767,min(32767,round(v*scale))) for v in g['p']],'h'),'n':put([max(-127,min(127,round(v*127))) for v in g['n']],'b'),'c':put([round(max(0,min(1,c))**.5*255) for c in g['c']],'B'),'i':put(g['i'],'H')}
    out[name]=q; print(name,tris,'tris',{m:len(g['p'])//3 for m,g in groups.items()})
    if '--render' in sys.argv: render(name)
def render(name):
    sc=bpy.context.scene; sc.cycles.samples=24; sc.render.resolution_x=520; sc.render.resolution_y=420; sc.view_settings.view_transform='AgX'
    for o in parts:
        for j,m in enumerate(o.data.materials):
            m.use_nodes=True; b=m.node_tree.nodes.get('Principled BSDF'); gl=m.name.startswith('glass'); b.inputs['Base Color'].default_value=(.02,.02,.03,1) if gl else(*o['c'],1); b.inputs['Roughness'].default_value=.1 if gl else {'paint':.25,'body':.25,'fruit2':.4,'bronze':.35,'clay':.7}.get(o['m'],.6); b.inputs['Metallic'].default_value=.8 if o['m']=='bronze' else 0
    sc.world.use_nodes=True; sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.5,.65,.9,1); sc.world.node_tree.nodes['Background'].inputs[1].default_value=.6
    l=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); l.data.energy=4; l.data.color=(1,.82,.6); l.rotation_euler=(1,.2,-.7); bpy.context.collection.objects.link(l)
    big=name in('car','elephant','rhino','giraffe','zebra'); c=bpy.data.objects.new('c',bpy.data.cameras.new('c')); bpy.context.collection.objects.link(c); c.location=(3.9,5.2,2.3) if big else(1.9,-2.8,1.9); t=Vector((0,0,.6 if big else .75)); c.rotation_euler=(t-c.location).to_track_quat('-Z','Y').to_euler(); sc.camera=c; sc.render.filepath=f'tools/blend/{name}.png'; bpy.ops.render.render(write_still=True)
only=[a for a in sys.argv[1:] if a[0]!='-']
A='a/'
if '--people' in sys.argv:
    for f in PEOPLE: clear(); f(); export(f.__name__)
    save(A+'people.txt')
elif '--dogs' in sys.argv:
    for f in DOGS: clear(); f(); export(f.__name__)
    save(A+'dogs.txt')
elif '--beasts' in sys.argv:
    for f in BEASTS: clear(); f(); export(f.__name__)
    save(A+'beasts.txt')
elif '--gazelles' in sys.argv:
    for f in GAZELLES: clear(); f(); export(f.__name__)
    save(A+'gazelles.txt')
else:
    for f in(boiler,ac,dish,tank,chair,gas,crate,car):
        if only and f.__name__ not in only: continue
        clear(); f(); export(f.__name__)
    if not only: save(A+'models.txt')
