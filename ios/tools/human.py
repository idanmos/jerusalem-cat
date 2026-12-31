# human.py : a human body from numbers, and small tools for its clothes. Used by people.py
# The body is MakeHuman's base mesh with its shapes and its rig (MakeHuman and MPFB2 assets, CC0 1.0: free of any claim).
# It is not in the repository. HUMAN names the folder that holds it (3dobjs, targets, rigs, mesh_metadata). A copy, with its licence, is inside the Python package `anny`:
#   python3 -m pip download --no-deps anny==0.6.2 && unzip anny-*.whl 'anny/data/mpfb2/*'     then HUMAN=anny/data/mpfb2
import json, gzip, os, numpy as np
from sculpt import unit
B=os.environ['HUMAN'].rstrip('/')+'/'
G=json.load(open(B+'mesh_metadata/basemesh_vertex_groups.json')); RIG=json.load(open(B+'rigs/standard/rig.default.json')); W=json.load(open(B+'rigs/standard/weights.default.json'))['weights']
V0,Q=[],[]
for l in open(B+'3dobjs/base.obj'):
    if l[:2]=='v ': V0.append([float(x) for x in l.split()[1:4]])
    elif l[:2]=='f ': Q.append([int(x.split('/')[0])-1 for x in l.split()[1:]])
V0=np.array(V0); Q=np.array([q if len(q)==4 else q+[q[-1]] for q in Q])
ids=lambda n: np.concatenate([np.arange(a,b+1) for a,b in G[n]])
def target(n):
    v=np.zeros_like(V0)
    for l in gzip.open(B+'targets/'+n+'.target.gz','rt'):
        q=l.split()
        if len(q)==4 and q[0][0]!='#': v[int(q[0])]=[float(x) for x in q[1:]]
    return v
def aim(a,b):
    a,b=unit(np.array(a,float)),unit(np.array(b,float)); v=np.cross(a,b); c=a@b; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
def spin(ax,t):
    x,y,z=unit(np.array(ax,float)); K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]]); return np.eye(3)+np.sin(t)*K+(1-np.cos(t))*K@K
def shape(mix,tall=1.72):
    v=V0.copy()
    for n,k in mix.items(): v+=target(n)*k
    body=v[:13380]; k=tall/(body[:,1].max()-body[:,1].min()); return (v-[0,body[:,1].min(),0])*k
def pose(v,arm=(.13,-1,-.02),fore=(.05,-1,.12),hand=(-.02,-1,.10),twist=.0,curl=.2):
    H={b:v[ids(d['head']['cube_name'])].mean(0) for b,d in RIG.items() if d['head']['strategy']=='CUBE'}
    kids={}; [kids.setdefault(d.get('parent') or '',[]).append(b) for b,d in RIG.items()]
    M={}; sided=lambda t,s:np.array(t,float)*[s,1,1]
    def go(b,R,t):                                                              # a point p goes to R p + t
        s=1 if b.endswith('.L') else -1; n=b[:-2]; new=None
        d=lambda to: R@(H[to+b[-2:]]-H[b])
        if n=='upperarm01': new=aim(d('lowerarm01'),sided(arm,s))
        elif n=='lowerarm01': new=spin(sided(fore,s),s*twist*.5)@aim(d('wrist'),sided(fore,s))
        elif n=='wrist': new=spin(sided(hand,s),s*twist*.5)@aim(d('finger3-1'),sided(hand,s))
        elif n=='upperleg01': h=R@H[b]+t; new=aim(d('lowerleg01'),[s*.094-h[0],0-(h[1]-.5),.0-h[2]+.005])
        elif n=='lowerleg01': new=aim(d('foot'),[0,-1,-.035])
        elif n=='foot': new=np.linalg.inv(R)                                    # flat on the ground
        elif n.startswith('finger') and n[6]!='1': ax=R@unit(H['finger2-1'+b[-2:]]-H['finger5-1'+b[-2:]]); new=spin(ax,s*curl*(1.0+.12*int(n[6]))*(.6 if n[-1]=='1' else 1))
        if new is not None: h=R@H[b]+t; R=new@R; t=h-R@H[b]
        M[b]=(R,t); [go(c,R,t) for c in kids.get(b,[])]
    [go(b,np.eye(3),np.zeros(3)) for b in kids['']]
    out=np.zeros_like(v); sum_=np.zeros(len(v))
    for b,l in W.items():
        if b not in M or not l: continue
        i=np.array([int(a) for a,_ in l]); w=np.array([k for _,k in l],float); R,t=M[b]; np.add.at(out,i,w[:,None]*(v[i]@R.T+t)); np.add.at(sum_,i,w)
    ok=sum_>1e-6; out[ok]/=sum_[ok,None]; out[~ok]=v[~ok]; return out
def ten():                                                                      # the rig's bones gathered into the game's ten (left is -x there, +x here before the turn)
    w=np.zeros((len(V0),10))
    for b,l in W.items():
        n=b[:-2]; L=b.endswith('.L')
        if n.startswith('upperarm'): k=2 if L else 4
        elif n.startswith(('lowerarm','wrist','finger','metacarpal')): k=3 if L else 5
        elif n.startswith('upperleg'): k=6 if L else 8
        elif n.startswith(('lowerleg','foot','toe')): k=7 if L else 9
        elif b in('head','jaw','neck03','neck02') or b.startswith(('special','levator','oculi','orbicularis','oris','risorius','temporalis','tongue','eye')): k=1
        else: k=0
        for a,x in l: w[int(a),k]+=x
    s=w.sum(1,keepdims=True); w[s[:,0]<1e-6,1]=1; return w/np.maximum(w.sum(1,keepdims=True),1e-9)
# ---- small mesh tools: a mesh is (points, triangles, extra numbers of each point)
def tris(q): t=np.vstack([q[:,[0,1,2]],q[:,[0,2,3]]]); return t[t[:,1]!=t[:,2]] if True else t
def tidy(p,f,x): f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,2]!=f[:,0])]; u,i=np.unique(f,return_inverse=True); return p[u],i.reshape(-1,3),x[u]
def split(p,f,x,times=1):                                                       # Loop's smooth subdivision
    for _ in range(times):
        e=np.sort(np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),1); u,i,c=np.unique(e,axis=0,return_inverse=True,return_counts=True); i=i.ravel(); n=len(p); m=len(f); far=np.concatenate([f[:,2],f[:,0],f[:,1]])
        def mid(a,smooth):
            s=np.zeros((len(u),a.shape[1])); np.add.at(s,i,a[far]); E=a[u[:,0]]+a[u[:,1]]; return np.where((c==2)[:,None],E*.375+s*.125,E*.5) if smooth else E*.5
        edge=c==1; val=np.zeros(n); np.add.at(val,u.ravel(),1); s=np.zeros_like(p); np.add.at(s,u[:,0],p[u[:,1]]); np.add.at(s,u[:,1],p[u[:,0]])
        b=(.625-(.375+.25*np.cos(2*np.pi/np.maximum(val,3)))**2)/np.maximum(val,1); old=p*(1-val*b)[:,None]+s*b[:,None]
        bs=np.zeros_like(p); bn=np.zeros(n); U=u[edge]; np.add.at(bs,U[:,0],p[U[:,1]]); np.add.at(bs,U[:,1],p[U[:,0]]); np.add.at(bn,U.ravel(),1); on=bn==2; old[bn>0]=p[bn>0]; old[on]=p[on]*.75+bs[on]*.125
        p=np.vstack([old,mid(p,True)]); x=np.vstack([x,mid(x,False)]); a,b_,c_=i[:m]+n,i[m:2*m]+n,i[2*m:]+n
        f=np.vstack([np.stack(t,1) for t in((f[:,0],a,c_),(f[:,1],b_,a),(f[:,2],c_,b_),(a,b_,c_))])
    return p,f,x
def clip(p,f,x,d):                                                              # keep where d > 0, cut exactly along d = 0
    P,X,D=list(p),list(x),d; new={}; out=[]
    def cut(a,b):
        k=(min(a,b),max(a,b))
        if k not in new: t=D[a]/(D[a]-D[b]); new[k]=len(P); P.append(p[a]+(p[b]-p[a])*t); X.append(x[a]+(x[b]-x[a])*t)
        return new[k]
    s=(d[f]>0).sum(1); out=list(map(tuple,f[s==3]))
    for t in f[(s>0)&(s<3)]:
        r=[]; 
        for a,b in zip(t,np.roll(t,-1)):
            if D[a]>0: r.append(a)
            if (D[a]>0)!=(D[b]>0): r.append(cut(a,b))
        out+= [(r[0],r[j],r[j+1]) for j in range(1,len(r)-1)]
    return tidy(np.array(P),np.array(out),np.array(X))
def near(n,f): e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]); e=np.unique(np.sort(e,1),axis=0); return e
def edges(f): e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]); u,i,c=np.unique(np.sort(e,1),axis=0,return_inverse=True,return_counts=True); return e[c[i.ravel()]==1]
def relax(p,f,times,k=.5,hold=None,keep=0):                                     # smooth; keep: how much of the size is given back (Taubin)
    e=near(len(p),f); n=np.zeros(len(p)); np.add.at(n,e.ravel(),1); b=edges(f); on=np.zeros(len(p),bool); on[b.ravel()]=True; bn=np.zeros(len(p)); np.add.at(bn,b.ravel(),1)
    def lap(p):
        s=np.zeros_like(p); np.add.at(s,e[:,0],p[e[:,1]]); np.add.at(s,e[:,1],p[e[:,0]]); s/=np.maximum(n,1)[:,None]
        r=np.zeros_like(p); np.add.at(r,b[:,0],p[b[:,1]]); np.add.at(r,b[:,1],p[b[:,0]]); s[on]=(r/np.maximum(bn,1)[:,None])[on]; return s-p
    for _ in range(times):
        d=lap(p)*k; p=p+(d if hold is None else d*hold[:,None])
        if keep: d=lap(p)*-k*keep; p=p+(d if hold is None else d*hold[:,None])
    return p
def normals(p,f): c=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]); n=np.zeros_like(p); [np.add.at(n,f[:,i],c) for i in range(3)]; return unit(n)
def hem(p,f,x,deep=.016,thick=.0035):                                            # a cloth's edge turns in
    b=edges(f)
    if not len(b): return p,f,x
    n=normals(p,f); u=np.unique(b); m={a:i for i,a in enumerate(u)}; e=near(len(p),f); s=np.zeros_like(p); c=np.zeros(len(p)); np.add.at(s,e[:,0],p[e[:,1]]); np.add.at(s,e[:,1],p[e[:,0]]); np.add.at(c,e.ravel(),1); into=unit((s/np.maximum(c,1)[:,None]-p)[u]); into=unit(into-(into*n[u]).sum(1,keepdims=True)*n[u])
    N=len(p); r1=p[u]-n[u]*thick; r2=r1+into*deep-n[u]*.002; K=len(u); F=[]
    for a,c_ in b: i,j=m[a],m[c_]; F+=[(c_,a,N+i),(c_,N+i,N+j),(N+j,N+i,N+K+i),(N+j,N+K+i,N+K+j)]
    return np.vstack([p,r1,r2]),np.vstack([f,F]),np.vstack([x,x[u],x[u]])
def sky(p,n,q,step=.011,rays=60):                                                # how open the sky is over each point; q: points that may hide it
    i=np.arange(rays)+.5; y=1-1.35*i/rays; a=i*2.39996; r=np.sqrt(np.maximum(0,1-y*y)); D=np.stack([r*np.cos(a),y,r*np.sin(a)],1); s=np.zeros(len(p)); all=np.zeros(len(p))
    for d in D:
        u=unit(np.cross(d,[.3,.1,.9])); v=np.cross(d,u); g=lambda z:((z@u/step).round().astype(int)+400,(z@v/step).round().astype(int)+400); Z=np.full((800,800),-9.); np.maximum.at(Z,g(q),q@d); w=np.maximum(0,n@d)*(.35+.65*max(d[1],0)); o=p+n*.008; s+=w*(Z[g(o)]<o@d+.018); all+=w
    return np.where(all>.5,s/np.maximum(all,.5),.35)
