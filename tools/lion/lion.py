# Lions for the sculptures of the city. The face and the front of the mane come from "Lion Head" by Poly Haven (CC0);
# body, back of the mane, tail and wings are modelled here. python lion.py sit|walk [--wings]; looks to -y in Blender, z up, metres.
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy,math,random
from mathutils import Vector as V,Matrix as M,Quaternion
from view import shot
pose=sys.argv[1];wings='--wings' in sys.argv;R=random.Random(4);pi=math.pi
bpy.ops.wm.open_mainfile(filepath=''+os.path.dirname(os.path.abspath(__file__))+'/head.blend')
for o in list(bpy.data.objects):
    if o.name!='h':bpy.data.objects.remove(o)
head=bpy.data.objects['h'];parts=[]
def pick(o):bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;return o
def ball(c,r,rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28,ring_count=18);o=bpy.context.object
    o.data.transform(M.Translation(V(c))@(M.Rotation(rot[2],4,'Z')@M.Rotation(rot[1],4,'Y')@M.Rotation(rot[0],4,'X'))@M.Diagonal((*r,1)));parts.append(o)
def limb(pts,sub=7): # a chain of balls along a smooth line: (x,y,z,r)
    P=[V(p[:3]) for p in pts];r=[p[3] for p in pts];n=len(P)
    for i in range(n-1):
        a,b,c,d=P[max(0,i-1)],P[i],P[i+1],P[min(n-1,i+2)]
        for k in range(sub+(i==n-2)):
            t=k/sub;q=.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3);ball(q,(r[i]+(r[i+1]-r[i])*t,)*3)
def lock(base,way,out,long,r): # one lock of the mane, bent like a flame
    side=way.cross(out).normalized()*R.uniform(-.3,.3);n=9
    for k in range(n):
        t=k/(n-1);q=base+way*long*t+side*long*math.sin(t*pi*1.3)*.35+out*(.03*math.sin(t*pi)+.02*t);w=r*(math.sin(min(1,t*1.25+.25)*pi*.62))*(1-t**3*.85);e=out.to_track_quat('Z','Y').to_euler();ball(q,(max(.008,w),max(.008,w),max(.006,w*.75)))
def paw(x,y,turn=0,s=1):
    ball((x,y-.03*s,.065*s),(.105*s,.15*s,.075*s))
    for k in(-1.5,-.5,.5,1.5):ball((x+k*.05*s,y-(.15-abs(k)*.018)*s,.05*s),(.03*s,.05*s,.05*s))
S=2.55
if pose=='sit':
    HEAD=V((0,-.47,.52));TIP=-.03
    limb([(0,-.12,1.02,.26),(0,-.02,.86,.31),(0,.14,.62,.31),(0,.3,.42,.29),(0,.44,.3,.24)])
    ball((0,-.3,.84),(.27,.22,.34),(-.15,0,0));ball((0,-.13,.5),(.2,.2,.26))
    for s in(-1,1):
        ball((s*.19,-.24,.86),(.13,.18,.26),(.2,0,0))
        limb([(s*.2,-.27,.8,.125),(s*.195,-.33,.56,.098),(s*.19,-.4,.34,.078),(s*.19,-.41,.16,.07),(s*.19,-.43,.06,.075)]);paw(s*.19,-.45)
        ball((s*.27,.2,.36),(.15,.33,.29),(.35,0,0));ball((s*.31,-.02,.33),(.1,.17,.16),(.5,0,0));ball((s*.27,.42,.2),(.13,.19,.18))
        limb([(s*.34,-.1,.24,.085),(s*.35,.08,.12,.07),(s*.35,-.04,.06,.065),(s*.35,-.16,.055,.065)]);paw(s*.35,-.2)
    limb([(0,.6,.16,.05),(.1,.76,.06,.043),(.34,.72,.045,.04),(.52,.46,.045,.038),(.55,.16,.05,.036)])
    tuft=[(.55,.1,.06),(.53,-.02,.07),(.5,-.12,.06)]
    maneC,maneR=V((0,-.27,1.13)),V((.37,.33,.46))
else:
    HEAD=V((0,-.98,.56));TIP=0
    limb([(0,-.62,1.02,.27),(0,-.42,.98,.29),(0,-.12,.93,.27),(0,.2,.92,.24),(0,.46,.95,.25),(0,.62,.93,.2)]);ball((0,-.7,.86),(.24,.2,.29));ball((0,-.25,.8),(.22,.38,.21))
    for s,f,h in((-1,-.26,.2),(1,.1,-.16)):
        ball((s*.2,-.55,.88),(.12,.19,.29),(.15,0,0))
        limb([(s*.2,-.56,.82,.13),(s*.2,-.55+f*.25,.58,.1),(s*.2,-.58+f*.7,.36,.078),(s*.2,-.58+f*.95,.17,.068),(s*.2,-.61+f,.06,.075)]);paw(s*.2,-.63+f)
        ball((s*.18,.5,.8),(.13,.23,.29),(-.15,0,0))
        limb([(s*.19,.47,.76,.17),(s*.2,.4+h*.4,.55,.125),(s*.2,.54+h*.8,.36,.075),(s*.2,.6+h,.24,.064),(s*.2,.53+h,.1,.06),(s*.2,.5+h,.05,.066)]);paw(s*.2,.46+h)
    limb([(0,.75,1,.055),(0,.93,1.0,.046),(.03,1.08,.8,.042),(.06,1.13,.55,.038),(.08,1.27,.42,.036)]);tuft=[(.08,1.3,.41),(.09,1.38,.44),(.09,1.44,.5)]
    maneC,maneR=V((0,-.76,1.14)),V((.37,.36,.46))
limb([(*q,r) for q,r in zip(tuft,(.05,.07,.012))])
# the mane behind the face: a full neck, covered with locks that fall back and down
ball(maneC,maneR*.97);ball(maneC+V((0,.12,-.3)),(.29,.26,.36))
spots=[]
for k in range(1500): # locks as even as scales, from the crown down over the shoulders
    u=R.uniform(-.95,1);a=R.uniform(-.45,pi+.45);h=math.sqrt(1-u*u);d=V((h*math.cos(a),h*math.sin(a),u));p=maneC+V((d.x*maneR.x,d.y*maneR.y,d.z*maneR.z))
    if u<0:p+=V((0,.1,-.22))*-u
    if all((p-q[0]).length>.088 for q in spots):spots.append((p,V((d.x/maneR.x,d.y/maneR.y,d.z/maneR.z)).normalized()))
fall=V((0,.6,-.8))
for p,out in spots:way=(fall-out*fall.dot(out)).normalized();lock(p-out*.012,way,out,R.uniform(.24,.36),R.uniform(.045,.058))
feathers=[]
if wings: # raised wings: three rows of long feathers behind an arm; the feathers stay sharp, so they are joined after the smoothing
    def feather(a,d,w,n,row):
        L=d.length;z=d.normalized();x=n.cross(z).normalized();y=z.cross(x);v=[];f=[]
        for k in range(9):
            t=k/8;ww=w*(.62+.38*min(1,t*3))*(math.sqrt(max(0,1-((t-.78)/.22)**2)) if t>.78 else 1);c=a+d*t+n*(.09*L*t*t+.012*row)
            v+=[c-x*ww,c+y*.022*(1-t*.6),c+x*ww,c-y*.012]
            if k:b=4*k;f+=[(b-4+q,b-4+(q+1)%4,b+(q+1)%4,b+q) for q in range(4)]
        me=bpy.data.meshes.new('f');me.from_pydata(v,[],f);me.update();o=bpy.data.objects.new('f',me);bpy.context.collection.objects.link(o);feathers.append(o)
    for s in(-1,1):
        n=V((s,-.05,.1)).normalized();arm=[V((s*.26,-.5,1.12)),V((s*.36,-.46,1.42)),V((s*.44,-.26,1.74)),V((s*.47,.0,1.92))]
        limb([(*q,r) for q,r in zip(arm,(.11,.08,.062,.04))])
        for row,(cnt,length,w) in enumerate(((13,1.12,.085),(11,.7,.078),(9,.4,.07))):
            for k in range(cnt):
                t=k/(cnt-1);u=t*2.999;b=int(u);a=arm[b].lerp(arm[b+1],u-b);g=.12+1.0*t
                feather(a,V((s*.1,math.cos(g),math.sin(g)))*length*(.62+.38*math.sin(pi*(.12+t*.62))),w,n,row)
pick(parts[0]);[p.select_set(True) for p in parts];bpy.ops.object.join();body=bpy.context.object
def mod(o,kind,**k):
    m=o.modifiers.new('m',kind);[setattr(m,a,b) for a,b in k.items()];pick(o);bpy.ops.object.modifier_apply(modifier=m.name)
mod(body,'REMESH',mode='VOXEL',voxel_size=.011);mod(body,'SMOOTH',factor=.5,iterations=5 if wings else 7)
# the face: cut from its stand
import bmesh
bm=bmesh.new();bm.from_mesh(head.data);bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,0,.078),plane_no=(0,0,1),clear_inner=True);bm.to_mesh(head.data);bm.free()
head.data.transform(M.Translation(HEAD)@M.Rotation(TIP,4,'X')@M.Scale(S,4))
T=int(os.environ.get("TRIS","11000"));tris=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons)
mod(head,'DECIMATE',ratio=T*.42/tris(head));mod(body,'DECIMATE',ratio=T*.58/tris(body))
pick(body);head.select_set(True);[o.select_set(True) for o in feathers];bpy.ops.object.join();lion=bpy.context.object;bpy.ops.object.shade_smooth()
name=pose+('w' if wings else '');print(name,tris(lion),[round(v,2) for v in lion.dimensions]);bpy.ops.wm.save_as_mainfile(filepath=f'/tmp/lh/{name}.blend')
if '--save' in sys.argv: # points (millimetres), normals and corners, as in the game's other models; the lion looks to -z
    import json,struct,base64
    me=lion.data;me.calc_loop_triangles();key={};P=[];N=[];I=[];near=[[] for _ in me.vertices];[(near[a].append(b),near[b].append(a)) for a,b in(e.vertices for e in me.edges)]
    # shade in the hollows between the locks
    dip=[sum((me.vertices[w].co-v.co).normalized().dot(v.normal) for w in near[v.index])/max(1,len(near[v.index])) for v in me.vertices];dip=[(d+sum(dip[w] for w in near[i])/max(1,len(near[i])))/2 for i,d in enumerate(dip)];C=[]
    for t in me.loop_triangles:
        for l in t.loops:
            v=me.loops[l].vertex_index
            if v not in key:key[v]=len(key);c=me.vertices[v].co;n=me.vertices[v].normal;P+=[round(c.x*8000),round(c.z*8000),round(c.y*8000)];N+=[round(n.x*127),round(n.z*127),round(n.y*127)];C.append(max(60,min(255,round(235-dip[v]*420))))
            I.append(key[v])
    p=struct.pack('<%dh'%len(P),*P);p+=b'\0'*(-len(p)%4);q=struct.pack('<%db'%len(N),*N);q+=b'\0'*(-len(q)%4);i=struct.pack('<%dH'%len(I),*I)
    h=json.dumps({'p':[0,len(P)],'n':[len(p),len(N)],'i':[len(p)+len(q),len(I)],'c':[len(p)+len(q)+len(i),len(C)]},separators=(',',':')).encode();h+=b' '*(-(4+len(h))%4)
    open(f'a/lion_{name}.txt','w').write(base64.b64encode(struct.pack('>I',len(h))+h+p+q+i+bytes(C)).decode())
m=bpy.data.materials.new('g');m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF'];b.inputs['Base Color'].default_value=(.8,.5,.16,1);b.inputs['Metallic'].default_value=.6;b.inputs['Roughness'].default_value=.42;lion.data.materials.clear();lion.data.materials.append(m)
shot(f'/tmp/lh/{name}',(0,0 if pose=='sit' else .1,.8),[(1.6,-3.6,.9),(4,.2,.5),(2.2,3.2,1.3)],res=(460,520))
