# people.py : the people of Nahlaot -> Data/Places/people.things
#   HUMAN=<folder of the human base> python3 ios/tools/people.py          see human.py for where the base comes from
# Each is a human body with its clothes on. The clothes are cut from the body's own skin, let loose, folded and hemmed; what they hide is left out.
# Metres; a grown person is 1.72 high. They look to -z. uv0: side and height at rest; uv1: the kind of surface, and the bones as in gazelles.py; color: its colour, and how open the sky is.
from human import *
from sculpt import Body, tube, globe, write
from scipy.spatial import cKDTree
import fast_simplification
TORSO, HEAD, LUP, LOW, RUP, ROW, LTHIGH, LSHANK, RTHIGH, RSHANK = range(10)     # left is -x, as in personLimbs
SKIN, CLOTH, HAIR, SHOE, EYE, KNIT, LIP = range(7)
def rgb(h): c = np.array([h >> 16, h >> 8 & 255, h & 255]) / 255; return np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def noise(p, s, seed=0):                                                         # soft bumps
    q = np.asarray(p) * s + seed; return (np.sin(q[..., 0] * 1.7 + 2.1 * np.sin(q[..., 1] * .9)) + np.sin(q[..., 1] * 1.3 + 1.7 * np.sin(q[..., 2] * 1.1 + 1)) + np.sin(q[..., 2] * 1.9 + 1.9 * np.sin(q[..., 0] * .8 + 2))) / 3

TEN=ten(); step=lambda a,b,x: (lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
SKINF=tris(Q[(Q<13380).all(1)])
class Person:
    def __init__(self,seed,mix,skin,woman=False,child=False,stoop=0.,face={},ease=1.):
        self.seed,self.woman,self.child,self.tone,self.stoop,self.ease,self.parts=seed,woman,child,rgb(skin),stoop,ease,[]
        m={**mix,**face}; v=pose(shape(m),twist=-.35,curl=.3); v=v*[-1,1,-1]; self.v=v
        self.p,self.f,self.x=tidy(v[:13380],SKINF,TEN[:13380]); self.n=normals(self.p,self.f); self.tree=cKDTree(self.p)
        self.le,self.re=v[14598:14670],v[ids('helper-r-eye')]; e=(self.le.mean(0)+self.re.mean(0))/2; self.eye=e
        self.mouth=v[ids('joint-mouth')].mean(0) if 'joint-mouth' in G else None
    def add(self, q, kind, color, bones, shade=1.0):
        p, n, f = q; A, B, k = (np.broadcast_to(np.asarray(v), len(p)) for v in bones); c = np.broadcast_to(color, (len(p), 3))
        self.parts.append((p, n, p[:, :2], np.stack([np.full(len(p), float(kind)), A + 32 * B + 1024 * np.round(k * 63)], 1), np.concatenate([np.sqrt(np.clip(c, 0, 1)), np.broadcast_to(shade, len(p))[:, None]], 1) * 255, f))
    def skin(self, b, kind, color, low, high, step, faces, soft=.02, paint=None, bones=None):
        p, n, f = b.skin(low, high, step, faces); self.add((p, n, f), kind, color if paint is None else paint(p, color), bones(p) if bones else b.bones(p, soft), b.shade(p, n, .12))
    def put(self,p,f,x,kind,color,faces=None,n=None,uv=None,flat=False):          # thin the mesh, take the normals and bones of the fine one
        n=normals(p,f) if n is None else n; c=np.broadcast_to(color,(len(p),3))
        if faces and len(f)>faces*1.1:
            P,F=fast_simplification.simplify(p.astype(np.float32),f.astype(np.int32),target_count=faces,agg=4); P=P.astype(float); d,i=cKDTree(p).query(P,3); w=1/np.maximum(d,1e-5)**2; w/=w.sum(1,keepdims=True); g=lambda a:(a[i]*w[...,None]).sum(1); n,x,c,p,f=unit(g(n)),g(x),g(c),P,F
        o=np.argsort(-x,1); i=np.arange(len(p)); a,b=o[:,0],o[:,1]; k=x[i,b]/(x[i,a]+x[i,b]); k=np.where(k>.02,k,0); b=np.where(k>0,b,a)
        self.add((p,n,f),kind,c,(a,b,k)); 
        if uv is not None: self.parts[-1]=(*self.parts[-1][:2],uv,*self.parts[-1][3:])
    def fit(self,p,least):                                                       # a cloth never goes into the body
        for _ in range(2): d,i=self.tree.query(p,4); w=1/np.maximum(d,1e-4); w/=w.sum(1,keepdims=True); q=(self.p[i]*w[...,None]).sum(1); n=unit((self.n[i]*w[...,None]).sum(1)); far=((p-q)*n).sum(1); p=p+n*np.maximum(0,least-far)[:,None]
        return p
    def neckline(self,p): X,Z=np.abs(p[:,0]),p[:,2]; return self.ny+.55*(Z-.02)+2.4*np.maximum(0,X-.047)+.8*np.maximum(0,Z-.05)
    ny=1.455
    def flesh(self,line=None):
        y=self.p[:,1]; s=self; e=self.eye
        p,f,x=clip(self.p,self.f,self.x,y-self.neckline(self.p)+.028) # head and neck
        inside=(np.abs(p[:,0])<.026)&(np.abs(p[:,1]-(e[1]-.066))<.03)&(p[:,2]>e[2]+.022); f=f[~inside[f].any(1)]; p,f,x=tidy(p,f,x)
        self.put(p,f,x,SKIN,self.paint(p),7000,uv=None)
    def paint(self,p):
        e=self.eye; h,b,a=p[:,1]-e[1],p[:,2]-e[2],np.abs(p[:,0]); c=np.tile(self.tone,(len(p),1)); red=.5*np.exp(-((a-.043)/.02)**2-((h+.034)/.018)**2)*(b<.05)+.55*np.exp(-(a/.013)**2-((h+.036)/.013)**2)*(b<0)+.5*((a>.07)&(b>.05)&(b<.13)&(h<.03)&(h>-.045))
        c=c*(1+red[:,None]*[.12,-.16,-.20]); c*=(1-.22*np.exp(-((a-.03)/.017)**2-((h+.004)/.011)**2)*(b<.03))[:,None]
        lip=np.clip(1.25-((a/.026)**2+((h-self.lip[1]+e[1])/(.0098*self.lipw))**2),0,1)*(b<.012); lip=np.clip(lip*3,0,1); c=c*(1-lip[:,None])+lip[:,None]*(self.tone*[.86,.66,.62] if not self.woman else self.tone*[.82,.42,.42])
        if self.beard: s=step(-.004,.016,self.jaw(p)); c=c*(1-self.beard*s[:,None])+self.beard*s[:,None]*self.hairc*.8
        g=c.mean(1,keepdims=True); c=c*.9+g*.1
        if self.line is not None: d=h-np.interp(b,*self.line)-(0 if self.woman else .012*np.exp(-((a-.043)/.017)**2))*(b<.05); k=.55*step(-.009,.004,d)*(np.abs(a)<.078); c=c*(1-k[:,None])+self.hairc*k[:,None]
        return c
    line=None
    def head(self,hair,style,brow=None,beard=0.,lipw=1.):
        e=self.eye; self.hairc=rgb(hair); self.beard=beard; self.lipw=lipw; front=self.p[(np.abs(self.p[:,0])<.003)&(self.p[:,1]<e[1]-.045)&(self.p[:,1]>e[1]-.095)&(self.p[:,2]<e[2]+.01)]
        self.lip=np.array([0,e[1]-.0705,0]); self.line=self.LINE if style in('crop','curly','tail') else None; self.flesh()
        for q,name in((self.le,'helper-l-eye'),(self.re,'helper-r-eye')):
            i=ids(name); f=tris(Q[np.isin(Q,i).all(1)])-i[0]; c=q.mean(0); s=np.sign(c[0]); x=np.zeros((len(q),10)); x[:,1]=1; q2,f2,x2=split(q,f,x,1); self.put(q2,f2,x2,EYE,rgb(self.iris),uv=np.stack([s*.0305+(q2[:,0]-c[0])*.92,1.6185+(q2[:,1]-c[1])*.92],1))
        for s in 'lr':
            for k in '2':
                n=f'helper-{s}-eyelashes-{k}'; i=ids(n); f=tris(Q[np.isin(Q,i).all(1)]); 
                if len(f): p,f,x=tidy(self.v,f,TEN); f=np.vstack([f,f[:,::-1]]); self.put(p,f,x*0+np.eye(10)[1],HAIR,rgb(0x1a110c) if self.woman else self.hairc*.7,n=np.tile([0,.6,-.8],(len(p),1)))
        # brows: a piece of the forehead lifted a hair's breadth
        m=self.x[:,1]>.9; p,f,x=clip(self.p,self.f,self.x,np.where(m&(self.p[:,2]<e[2]+.03),(.04-np.abs(self.p[:,1]-e[1]-.02)),-1)); p,f,x=split(p,f,x,2); a=np.abs(p[:,0]); t=np.clip((a-.012)/.042,0,1); mid=e[1]+.0185+.0085*np.sin(t*2.3)-.004*t; w=(.0042 if not self.woman else .0028)*(1-.55*t)*step(.010,.018,a)*(1-step(.049,.056,a)); p,f,x=clip(p,f,x,w-np.abs(p[:,1]-mid)-.0004+.0006*np.sin(a*2600+p[:,1]*900))
        n=normals(p,f); self.put(p+n*.0011,f,x,HAIR,rgb(brow or hair),500,n=n)
        self.hair(style)
    def scalp(self,line,extra=0.,sub=1,rough=0.,recede=0.):
        e=self.eye; p,f,x=clip(self.p,self.f,self.x,np.where(self.x[:,1]>.5,self.p[:,1]-e[1]+.12,-1)); p,f,x=split(p,f,x,sub); h,b=p[:,1]-e[1],p[:,2]-e[2]; a=np.abs(p[:,0]); front=np.clip(1-b/.05,0,1); d=h-np.interp(b,line[0],line[1])-extra+rough*(np.sin(a*900+b*500)*np.sin(b*1300+h*700+p[:,0]*420))-front*(recede*np.exp(-((a-.043)/.017)**2)-.012*step(.05,.075,a)-.004*np.exp(-(a/.014)**2)); return clip(p,f,np.hstack([x,d[:,None]]),d)
    LINE=([-.03,.0,.03,.05,.062,.072,.080,.086,.118,.126,.15,.2],[.064,.064,.056,.044,.02,-.012,-.012,.034,.034,-.03,-.058,-.066])
    def hair(self,style):
        S=self.seed; e=self.eye
        if style in('scarf',): return self.scarfs()
        L=self.LINE; T={'crop':.010,'curly':.024,'grey':.019,'long':.012,'tail':.008}[style]
        if style=='grey': L=([-.03,.0,.03,.05,.065,.075,.086,.12,.15,.2],[.066,.062,.048,.026,-.004,-.02,.022,.0,-.056,-.07])
        if style in('long',): L=([-.03,.0,.03,.05,.065,.075,.09,.12,.15,.2],[.070,.066,.050,.030,.006,-.02,-.05,-.08,-.10,-.11])
        p,f,x=self.scalp(L,sub=2 if style!='curly' else 1,rough=.0035,recede=0 if self.woman else .012); d=x[:,-1]; x=x[:,:10]; n=normals(p,f); part=np.zeros(len(p)); h,b=p[:,1]-e[1],p[:,2]-e[2]; lay=np.arctan2(p[:,0],.02+np.maximum(b,0))
        amp={'curly':.007,'grey':.004}.get(style,.0014); fr={'curly':95,'grey':38}.get(style,60)
        t=T*step(0,.03,d)*(1+.35*step(.05,.11,p[:,1]-e[1]))+amp*noise(p,fr,S)*step(.0,.02,d)
        t=t+step(.0,.015,d)*(.0016*np.sin(lay*46+4*noise(p,13,S))+.0011*np.sin(lay*95+b*30+3*noise(p,21,S+1)))*(style!='curly'); p=p+n*np.maximum(t,.0006)[:,None]
        if style in('grey','long'): p=relax(p,f,3)
        if style=='long' or style=='tail' : part=np.abs(p[:,0]-.012)<.0025
        c=self.hairc*(1-.3*part[:,None]) if style=='long' else self.hairc
        self.put(p,f,x,HAIR,c,2800 if style=='curly' else 2600)
        if style=='tail':
            g=Body(.012,lambda q:.0018*np.sin(np.arctan2(q[...,0],q[...,2]-e[2]-.2)*9+q[...,1]*30)); y,z=e[1]+.045,e[2]+.185; g.ball(HEAD,(0,y,z),(.02,.02,.022)); g.cone(HEAD,(0,y-.005,z+.012),(0,y-.06,z+.04),.02,.027); g.cone(HEAD,(0,y-.06,z+.04),(.004,y-.2,z+.02),.027,.009); q=g.skin((-.06,y-.24,z-.05),(.06,y+.05,z+.1),.0045,1200); self.add(q,HAIR,self.hairc,(HEAD,HEAD,0)); r=np.linspace(0,2*np.pi,13); self.add(tube(np.stack([np.cos(r)*.019,y+.0*r,z+.012+np.sin(r)*.019],1),lambda k:.006,6),CLOTH,rgb(0xd0506a),(HEAD,HEAD,0))
        if style=='long':
            g=Body(.014,lambda q:.0032*np.sin(np.arctan2(q[...,0],q[...,2]-e[2]-.09)*17+q[...,1]*9)+.0015*noise(q,60,S))
            for s in(1,-1): g.cone(HEAD,(s*.072,e[1]+.03,e[2]+.095),(s*.082,e[1]-.10,e[2]+.10),.022,.026); g.cone(HEAD,(s*.082,e[1]-.10,e[2]+.10),(s*.088,e[1]-.27,e[2]+.085),.026,.012)
            for q in(-.05,0,.05): g.cone(HEAD,(q,e[1]+.02,e[2]+.165),(q*1.25,e[1]-.12,e[2]+.165),.034,.036); g.cone(HEAD,(q*1.25,e[1]-.12,e[2]+.165),(q*1.35,e[1]-.29,e[2]+.185),.036,.014)
            q=g.skin((-.15,e[1]-.33,e[2]-.0),(.15,e[1]+.1,e[2]+.26),.006,2600); self.add(q,HAIR,self.hairc,(HEAD,HEAD,0))
    def scarfs(self):
        e=self.eye; L=([-.03,.0,.03,.05,.07,.09,.12,.15,.2],[.060,.058,.050,.034,.012,-.006,-.028,-.05,-.055]); p,f,x=self.scalp(([a for a in L[0]],[b-.006 for b in L[1]])); d=x[:,-1]; x=x[:,:10]; n=normals(p,f); p,f,x=clip(p+n*(.005*step(0,.012,d))[:,None],f,x,.024-d); self.put(p,f,x,HAIR,self.hairc,700)
        p,f,x=self.scalp(L); d=x[:,-1]; x=x[:,:10]; n=normals(p,f); b=p[:,2]-e[2]; h=p[:,1]-e[1]; back=step(.06,.17,b); p=p+n*(.012+.022*back*step(-.03,.05,h))[:,None]; p=relax(p,f,14); n=normals(p,f); p=p+n*(.0032*np.sin((h*1.0-b*.75)*150+2*np.sin(p[:,0]*22))*step(0,.02,d)*(1-.4*back))[:,None]; p,f,x=hem(p,f,x,.012,.004); self.put(p,f,x,CLOTH,self.scarf,3400)
        fo=lambda q:.004*np.sin(q[...,1]*70+q[...,0]*55)+.002*noise(q,40,2); g=Body(.012,fo); y,z=e[1]-.035,e[2]+.18; g.ball(HEAD,(0,y+.01,z-.008),(.046,.042,.035)); g.cone(HEAD,(0,y-.015,z+.008),(.028,y-.2,z+.02),.018,.026,1.8); g.cone(HEAD,(0,y-.015,z+.008),(-.03,y-.15,z+.025),.017,.024,1.8); q=g.skin((-.1,y-.26,z-.07),(.1,y+.08,z+.09),.0055,2000); self.add(q,CLOTH,self.scarf,(HEAD,HEAD,0))
    def hands(self,bare):
        cut=1.27 if bare==2 else (1.24 if bare else self.wrist+.035); arm=self.x[:,3]+self.x[:,5]+(self.x[:,2]+self.x[:,4])
        for s in(-1,1): p,f,x=clip(self.p,self.f,self.x,np.where((arm>.5)&(self.p[:,0]*s>0),cut-self.p[:,1],-1)); tip=np.clip((.75-p[:,1])/.08,0,1)[:,None]; self.put(p,f,x,SKIN,self.tone*(1+tip*[.04,-.07,-.08]),2000 if bare else 1500)
    # ---- clothes
    def cloth(self,d,ease,soft,folds,sub=1):
        p,f,x=clip(self.p,self.f,self.x,d); hold=np.where(p[:,1]>1.36,np.clip((self.neckline(p)-p[:,1])/.05,0,1),1); p=relax(p,f,soft,hold=hold); p=self.fit(p,0.004+0*p[:,0]); n=normals(p,f); p=p+n*(ease(p)*(.35+.65*hold))[:,None]; p=relax(p,f,4,hold=hold); p,f,x=split(p,f,x,sub); n=normals(p,f); p=p+n*folds(p,n)[:,None]; return self.fit(p,.003),f,x
    def top(self,color,short=False,collar=True,open_=False,out=0.,hemline=.90,neck=0.,buttons=True,faces=5200,inner=False):
        S=self.seed; a=self.x[:,2:6].sum(1); y=self.p[:,1]; self.wrist=.895; sl=1.205 if short else self.wrist; X,Z=self.p[:,0],self.p[:,2]
        self.ny=(1.462 if not self.woman else 1.452)+neck; ny=self.neckline(self.p); d=np.where(a>.5,y-sl,y-hemline); d=np.minimum(d,ny-y)
        if inner: d=np.minimum(d,np.where(a>.4,-1,.13-np.abs(X)))
        if open_: d=np.where((Z<.02)&(a<.5),np.minimum(d,np.abs(X)-.012-.05*step(1.15,1.45,y)-.02*step(1.1,.9,y)),d)
        def ease(p): arm=np.abs(p[:,0])>.19; return self.ease*(np.where(arm,.0075+.005*(short),.009+.010*step(1.2,.95,p[:,1]))+out)
        def folds(p,n):
            x_,y_,z_=p.T; ax=np.abs(x_); arm=step(.185,.20,ax); near=lambda c,w:np.exp(-((y_-c)/w)**2)
            el=.0042*np.sin(y_*150+z_*70*np.sign(x_)+3*noise(p,14,S))*near(1.12,.075)*arm*(0 if short else 1)+.003*np.sin(y_*170+z_*40)*near(.925,.03)*arm*(0 if short else 1)
            pit=.0050*np.sin((ax*.75+y_*.65)*120+4*noise(p,9,S+2))*np.exp(-((ax-.155)/.05)**2)*near(1.27,.10)*(1-.5*arm)
            waist=.0050*np.sin(y_*62+ax*46*np.where(z_<0,1,-1)+3.2*noise(p,8,S+5))*near(1.02,.09)*(1-arm)
            hang=.0045*np.sin(x_*48+2.4*noise(p,6,S+7))*step(1.18,.95,y_)*(1-arm)
            return el+pit+waist+hang+.0016*noise(p,30,S)
        p,f,x=self.cloth(d,ease,40 if self.child else 24 if self.woman else 12,folds)
        if self.rim is not None and not inner:                                  # over the waist of a skirt
            c=self.rim[1]; q=p[:,[0,2]]-c; r=np.linalg.norm(q,axis=1); an=np.arctan2(q[:,0],q[:,1])%(2*np.pi); k=np.clip(np.searchsorted(-self.rim[2],-p[:,1]),0,len(self.rim[2])-1); lo=np.maximum(k-1,0); need=np.maximum(np.stack([np.interp(an,np.linspace(0,2*np.pi,113),np.r_[self.rim[0][m],self.rim[0][m][0]]) for m in range(len(self.rim[2]))])[k,np.arange(len(p))],np.stack([np.interp(an,np.linspace(0,2*np.pi,113),np.r_[self.rim[0][m],self.rim[0][m][0]]) for m in range(len(self.rim[2]))])[lo,np.arange(len(p))])+.006; g=np.maximum(0,need-r)*(p[:,1]<1.03)*(np.abs(x[:,2:6].sum(1))<.4); p=p.copy(); p[:,[0,2]]+=q/np.maximum(r,1e-6)[:,None]*g[:,None]
        P,F,X_=p,f,x; q=hem(p,f,x,.018,.004); self.put(*q,CLOTH,self.dye(q[0],rgb(color)),faces)
        if open_: return
        if buttons and collar:
            n=normals(P,F); g=clip(P+n*.0022,F,X_,np.where(P[:,2]<0,.0155-np.abs(P[:,0]),-1)); self.put(*hem(*g,.003,.002),CLOTH,rgb(color)*.97,700)
            t=cKDTree(g[0])
            for yb in np.arange(1.39,.93,-.082): d_,i=t.query((0,yb,-.16)); b=g[0][t.query((0,yb,g[0][i][2]))[1]]; self.add(globe((0,yb,b[2]-.0015),(.0052,.0052,.0022),8,4),SHOE,np.minimum(1,rgb(color)*.8+.12),(TORSO,TORSO,0))
            po=clip(P+n*.002,F,X_,np.where(P[:,2]<0,.047-np.maximum(np.abs(P[:,0]-.083)*1.0,np.abs(P[:,1]-1.255)*.85),-1)); self.put(*hem(*po,.003,.002),CLOTH,rgb(color)*.96,500)
        if inner and not collar: return
        # the edge of the neck, taken from the body itself
        P,F,_=clip(self.p,self.f,self.x,np.where((self.x[:,2:6].sum(1)<.5)&(self.p[:,1]>1.36),(self.neckline(self.p)-self.p[:,1]),-1)); n=normals(P,F); u=np.unique(edges(F)); u=u[(P[u][:,1]>1.36)&(np.abs(P[u][:,0])<.12)&(np.abs(self.neckline(P[u])-P[u][:,1])<.002)]; r=P[u]+n[u]*(.004+max(out,0)); c=np.array([0,0,r[:,2].mean()]); an=np.arctan2(r[:,0],-(r[:,2]-c[2])); o=np.argsort(an); an,r=an[o],r[o]; N=56; gap=.13 if collar else 0
        t=np.linspace(gap,2*np.pi-gap,N); tw=(t+np.pi)%(2*np.pi)-np.pi; R=np.stack([np.interp(tw,np.r_[an[-1]-2*np.pi,an,an[0]+2*np.pi],np.r_[r[-1:,k],r[:,k],r[:1,k]]) for k in range(3)],1)
        for k in range(3): R[2:-2,k]=np.convolve(R[:,k],np.ones(5)/5,'valid')
        out_=np.stack([np.sin(t),0*t,-np.cos(t)],1); up=np.array([0,1.,0]); tip=np.exp(-((np.minimum(t,2*np.pi-t)-gap)/.32)**2)[:,None]
        if collar: rows=[R-up*.008,R+up*.018-out_*.006,R+up*.034-out_*.010,R+up*.032-out_*.003,R+up*.006+out_*.010-up*.012*tip,R-up*(.012+.034*tip)+out_*(.017+.010*tip)+np.stack([np.sin(t)*0+np.where(t<np.pi,1,-1)*.016,0*t,0*t],1)*tip,R-up*(.011+.033*tip)+out_*(.013+.010*tip)+np.stack([np.where(t<np.pi,1,-1)*.016,0*t,0*t],1)*tip]
        else: rows=[R-up*.008+out_*.003,R-up*.002+out_*.0055,R+up*.007+out_*.0035,R+up*.009-out_*.0005,R+up*.002-out_*.002]
        pts=np.vstack(rows); M=len(rows); fs=[]
        for i in range(M-1):
            for j in range(N-1): a_,b_=i*N+j,i*N+j+1; fs+=[(a_,a_+N,b_),(b_,a_+N,b_+N)]
        fs=np.array(fs); n=normals(pts,fs); 
        if (n[N*2:N*4]*np.tile(out_,(2,1))).sum()<0: fs=fs[:,::-1]
        fs=np.vstack([fs,fs[:,::-1]+len(pts)]) if collar else fs; n=normals(pts,fs[:len(fs)//(2 if collar else 1)])
        if collar: pts=np.vstack([pts,pts-n*.0008]); n=np.vstack([n,-n])
        x=np.zeros((len(pts),10)); x[:,0]=1; self.put(pts,fs,x,CLOTH,np.minimum(1,rgb(color)*(1.03 if collar else .92)),n=n)
    def dye(self,p,c): return c
    rim=None
    def trousers(self,color,short=False,wide=1.,belt=None,jeans=False):
        S=self.seed; a=self.x[:,2:6].sum(1); y=self.p[:,1]; low=.52 if short else .055; d=np.where(a>.4,-1,np.minimum(1.0-y,y-low))
        def ease(p): return wide*(.004+.010*step(.9,.6,p[:,1])+(.012 if short else .016)*step(.62,.35,p[:,1])+(0 if short else .006)*step(.2,.08,p[:,1]))
        def folds(p,n):
            x_,y_,z_=p.T; ax=np.abs(x_); near=lambda c,w:np.exp(-((y_-c)/w)**2)
            return .0045*np.sin(y_*105+z_*45+3*noise(p,12,S))*near(.49,.065)*(1+.4*(z_>0))*(not short)+.0065*np.sin(y_*120+z_*50+2.5*noise(p,11,S+1))*near(.10,.05)*(not short)+.0045*np.sin((y_+ax*.9)*95+2*noise(p,9,S))*near(.80,.06)*(z_<.03)+.0035*np.sin(y_*60-ax*70+2*noise(p,9,S+4))*near(.70,.09)*(z_>0)+.0035*np.sin(x_*70+y_*9+3*noise(p,6,S+6))*step(.7,.3,y_)+.0012*noise(p,34,S)
        p,f,x=self.cloth(d,ease,16,folds); f=f; q=hem(p,f,x,.016,.004); c=rgb(color)
        if jeans: g=np.exp(-((q[0][:,1]-.62)/.17)**2)*(q[0][:,2]<-.01)*.35+.2*np.exp(-((q[0][:,1]-.5)/.05)**2); c=c*(1+g[:,None]*[1.0,.8,.6])
        self.put(*q,CLOTH,c,4000); self.legs_=(p,f,x)
        if short: self.shins(.6)
    def shins(self,top):
        a=self.x[:,2:6].sum(1); p,f,x=clip(self.p,self.f,self.x,np.where(a>.4,-1,np.minimum(top-self.p[:,1],self.p[:,1]-(-.02 if self.barefoot else .05)))); self.put(p,f,x,SKIN,self.tone,3000 if self.barefoot else 1300)
    barefoot=False
    def skirt(self,color,hem_=.2,flare=1.,pleats=9):
        S=self.seed; N,M=112,34; RAD,C=[],[]; r=np.random.default_rng(S); t=np.arange(N)/N*2*np.pi; dirs=np.stack([np.sin(t),np.cos(t)],1); tr=self.x[:,2:6].sum(1)<.3
        def ring(y,w=.02): q=self.p[tr&(np.abs(self.p[:,1]-y)<w)][:,[0,2]]; c=np.array([0,q[:,1].mean()]); return ((q-c)@dirs.T).max(0),c
        ph=r.uniform(0,6.28,4); wave=lambda t:.55*np.sin(pleats*t+ph[0]+.7*np.sin(2*t+ph[1]))+.3*np.sin((pleats+4)*t+ph[2])+.25*np.sin(4*t+ph[3]); P=[]; ys=np.r_[1.0,.985,np.linspace(.96,hem_,M-2)]; hip=np.zeros(N); 
        for y in ys:
            R,c=ring(max(y,.84)) ; R=np.maximum(R,hip*.985); hip=np.maximum(hip*.0,R) if y>.84 else hip; d=np.clip((.88-y)/(.88-hem_),0,1); rad=R+.009+(.075*d**1.1+.0)*flare+wave(t)*(.022*d**.8)*flare+.0022*np.sin(y*40+3*np.sin(t*3+S))*(1-d); 
            if y>.975: rad=R+.010
            RAD.append(rad); C.append(c[1]); P.append(np.stack([dirs[:,0]*rad,np.full(N,y)-.006*d*wave(t),dirs[:,1]*rad+c[1]],1))
        self.rim=(np.array(RAD)+(np.array(C)-C[0])[:,None]*dirs[:,1],np.array([0,C[0]]),ys)
        p=np.vstack(P); f=[]
        for i in range(M-1):
            for j in range(N): a,b=i*N+j,i*N+(j+1)%N; f+=[(a,a+N,b),(b,a+N,b+N)]
        f=np.array(f); n=normals(p,f)
        if (n*np.c_[p[:,0],0*p[:,0],p[:,2]]).sum()<0: f=f[:,::-1]
        x=np.zeros((len(p),10)); d=np.clip((.86-p[:,1])/.3,0,1); k=np.clip(.5+p[:,0]/.16,0,1); x[:,LTHIGH]=(1-k)*d; x[:,RTHIGH]=k*d; x[:,0]=1-d
        self.put(*hem(p,f,x,.012,.004),CLOTH,rgb(color),4600); self.shins(hem_+.22)
    def feet(self,color,sandal=False,high=0.):
        if sandal:
            for s,k in((-1,LSHANK),(1,RSHANK)):
                q=self.p[(self.p[:,0]*s>0)&(self.p[:,1]<.1)]; x=q[:,0].mean(); z0,z1=q[:,2].min(),q[:,2].max(); b=Body(.006); b.ball(k,(x+s*.004,-.002,z0+.075),(.049,.013,.09),melt=.02); b.ball(k,(x,-.002,z1-.055),(.038,.013,.062),melt=.02); self.add(b.skin((x-.08,-.03,z0-.04),(x+.08,.03,z1+.04),.006,500),SHOE,rgb(color)*.6,(k,k,0))
                for z in(z0+.075,z1-.06):
                    u=q[np.abs(q[:,2]-z)<.012]; a=np.linspace(0,np.pi,13); d=np.stack([np.cos(a),np.sin(a)],1); c=np.array([x,.02]); R=((u[:,:2]-c)@d.T).max(0)+.004; self.add(tube(np.stack([x+d[:,0]*R,.02+d[:,1]*R-.018*np.abs(d[:,0])**4,np.full(13,z)],1),lambda t_:.011,6,wide=np.full(13,.3)),SHOE,rgb(color),(k,k,0))
        else:
            for s,k in((-1,LSHANK),(1,RSHANK)):
                q=self.p[(self.p[:,0]*s>0)&(self.p[:,1]<.16)]; t=np.arange(44)/44*2*np.pi; d=np.stack([np.sin(t),np.cos(t)],1); ys=np.r_[.004,.018,.030,.042,.054,.066,.078,.090+high*.5,.102+high]; P=[]; z1=q[:,2].max()
                def around(y,m): # how far the foot reaches at this height or over it
                    u=q[q[:,1]>=y][:,[0,2]]-m; r=np.array([np.quantile((u@e_)[np.abs(u@[e_[1],-e_[0]])<.012],.97) if (np.abs(u@[e_[1],-e_[0]])<.012).any() else .02 for e_ in d]); r=np.maximum(r,.02)
                    for _ in range(3): r=(np.roll(r,1)+2*r+np.roll(r,-1))/4
                    return r
                base=q[q[:,1]<.03][:,[0,2]].mean(0); ank=q[(q[:,1]>.09)&(q[:,1]<.12)][:,[0,2]].mean(0)
                for y in ys:
                    k_=step(.03,.09,y); m=base*(1-k_)+ank*k_; r=around(min(y,.088),m)+.0070-.0010*(y>.08); toe=np.exp(-((t-np.pi)/.5)**2)*(1-k_)*.008; P.append(np.stack([m[0]+d[:,0]*(r+toe),np.full(44,y+.012*(d[:,1]>0)*(y>.085)),m[1]+d[:,1]*(r+toe)],1))
                P=np.vstack(P); F=[]
                for i in range(len(ys)-1):
                    for j in range(44): a,b=i*44+j,i*44+(j+1)%44; F+=[(a,a+44,b),(b,a+44,b+44)]
                F=np.array(F); n=normals(P,F)
                if (n[:44]*np.c_[d[:,0],0*t,d[:,1]]).sum()<0: F=F[:,::-1]
                c=np.zeros((len(P),10)); c[:,k]=1; P,F,c=split(P,F,c,1); P,F,c=hem(P,F,c,.012,.003); self.put(P,F,c,SHOE,rgb(color),1300)
                m=base; r=around(.0,m)+.009; ring=lambda y,o: np.stack([m[0]+d[:,0]*(r+o+np.exp(-((t-np.pi)/.5)**2)*.008),np.full(44,y),m[1]+d[:,1]*(r+o+np.exp(-((t-np.pi)/.5)**2)*.008)],1); P=np.vstack([ring(.020,-.004),ring(.018,0),ring(.002,0),ring(0,-.004),[[m[0],0,m[1]]]]); F=[]
                for i in range(3):
                    for j in range(44): a,b=i*44+j,i*44+(j+1)%44; F+=[(a,a+44,b),(b,a+44,b+44)]
                F+=[(132+j,176,132+(j+1)%44) for j in range(44)]; F=np.array(F); n=normals(P,F)
                if (n[44:88]*np.c_[d[:,0],0*t,d[:,1]]).sum()<0: F=F[:,::-1]
                x=np.zeros((177,10)); x[:,k]=1; self.put(P,F,x,SHOE,rgb(0xe8e4da if color==0xf0efea else 0x1c1714))
    def backpack(self,color):
        self.sack(color); X,Y,Z=self.p.T; a=self.x[:,2:6].sum(1); p,f,x=clip(self.p,self.f,self.x,np.where((a<.6)&(Y>1.10)&(Y<1.47),.021-np.abs(np.abs(X)-.098-.05*np.clip(1.3-Y,0,1)),-1)); p,f,x=clip(p,f,x,np.where(p[:,2]>.04,p[:,1]-1.32,1)); n=normals(p,f); p=relax(p,f,5)+n*.021; self.put(*hem(p,f,x,.004,.006),CLOTH,rgb(color)*.75,900)
    def jaw(self,p): # over 0 where a beard grows
        e=self.eye; h,b,a=p[:,1]-e[1],p[:,2]-e[2],np.abs(p[:,0]); cheek=np.interp(b,[-.02,.0,.02,.045,.07,.085,.10],[-.066,-.060,-.052,-.040,-.012,.0,-.05])-h; lips=np.sqrt((a/.027)**2+((h+.0705)/.0115)**2)-1; low=h+.128-.15*np.maximum(0,b-.03)
        tache=np.minimum(.030-a,np.minimum(-.050-h,h+.075)); return np.minimum(np.minimum(np.maximum(cheek,tache),lips*.02),np.minimum(low,.105-b))
    def beard_(self,color,thick):
        p,f,x=split(*clip(self.p,self.f,self.x,np.where(self.x[:,1]>.35,self.jaw(self.p)+.012,-1)),1); d=self.jaw(p)+.0025*np.sin(p[:,0]*700+p[:,1]*500); p,f,x=clip(p,f,np.hstack([x,d[:,None]]),d); d=x[:,-1]; n=normals(p,f); g=step(0,.028,d); p=p+n*(thick*g*(1+.8*step(-.06,-.12,p[:,1]-self.eye[1]))+.0022*g*noise(p*[2.2,.6,2.2],70,3))[:,None]; p[:,1]-=.012*g*step(-.07,-.12,p[:,1]-self.eye[1])*thick/.012; self.put(p,f,x[:,:10],HAIR,rgb(color),2600)
    def bag(self,color,side=-1):                                                   # a soft bag of cloth that hangs from the hand
        bone=LOW if side<0 else ROW; hnd=self.p[(self.x[:,bone]>.9)&(self.p[:,1]<.80)]; hx,hz=hnd[:,0].mean(),hnd[:,2].mean(); top=.70; N,M=40,16; t=np.arange(N)/N*2*np.pi; P=[]
        for i in range(M):
            k=i/(M-1); y=top-.02-.31*k; sg=lambda v,e_:np.sign(v)*np.abs(v)**e_; wz=.135*(1+.08*np.sin(k*3))*(1-.10*k**6); wx=.012+.040*np.sin(min(1,k*1.25)*np.pi/2)**1.3*(1-.25*k**8); w=.006*np.sin(t*7+k*5)*k*(1-k)*4; P.append(np.stack([hx+side*.012+sg(np.cos(t),.8)*(wx+w),np.full(N,y)-.012*np.cos(2*t)*(1-k)-.006*k*np.cos(t*2),hz+sg(np.sin(t),.62)*wz],1))
        P=np.vstack(P+[[[hx+side*.012,top-.332,hz]]]); f=[]
        for i in range(M-1):
            for j in range(N): a,b=i*N+j,i*N+(j+1)%N; f+=[(a,a+N,b),(b,a+N,b+N)]
        f+=[((M-1)*N+j,M*N,(M-1)*N+(j+1)%N) for j in range(N)]; f=np.array(f); n=normals(P,f)
        if (n[:N*M]*(P[:N*M]-[hx+side*.012,0,hz])*[1,0,1]).sum()<0: f=f[:,::-1]
        x=np.zeros((len(P),10)); x[:,bone]=1; self.put(*hem(P,f,x,.03,.003),CLOTH,rgb(color)); hy=hnd[:,1].min()+.055
        for d in(.013,-.013): u=np.linspace(-1,1,15); self.add(tube(np.stack([hx+side*.012*np.abs(u)+d*np.abs(u)**.5,top-.05+(hy-top+.05)*(1-np.abs(u)**2.2),hz+u*.062],1),lambda k:.006,6,wide=np.full(15,.5)),CLOTH,rgb(color)*.8,(bone,bone,0))
    def kippa(self,color,lift=.0115):
        e=self.eye; c=np.array([0,e[1]+.115,e[2]+.125]); p,f,x=clip(self.p,self.f,self.x,np.where(self.x[:,1]>.5,self.p[:,1]-e[1]-.0,-1)); p,f,x=split(p,f,x,1); p,f,x=clip(p,f,x,.082-np.linalg.norm((p-c)*[1,.9,1],axis=1)); n=normals(p,f); p=relax(p+n*(lift+.0045),f,8); self.put(*hem(p,f,x,.006,.003),KNIT,rgb(color),900)
    def cap(self,color):
        e=self.eye; L=([-.03,.0,.05,.1,.16,.2],[.050,.048,.040,.030,.012,.01]); p,f,x=self.scalp(L); x=x[:,:10]; n=normals(p,f); h=p[:,1]-e[1]; p=relax(p+n*(.016+.008*step(.05,.1,h))[:,None],f,10); p=p+normals(p,f)*.005; self.put(*hem(p,f,x,.01,.003),CLOTH,rgb(color),1500)
        t=np.linspace(-1,1,17); rows=[]
        for k in np.linspace(0,1,7): rows.append(np.stack([t*.076*(1-.12*k),e[1]+.060-.010*t*t-.016*k*k-.012*k*t*t,e[2]-.010+.045*t*t-.068*k*(1-.55*t*t)],1))
        P=np.vstack(rows); f=[]; 
        for i in range(6):
            for j in range(16): a,b=i*17+j,i*17+j+1; f+=[(a,b,a+17),(b,b+17,a+17)]
        f=np.array(f); n=normals(P,f); 
        if n[:,1].sum()<0: f=f[:,::-1]; n=-n
        x=np.zeros((2*len(P),10)); x[:,1]=1; self.put(np.vstack([P,P-[0,.004,0]]),np.vstack([f,f[:,::-1]+len(P)]),x,CLOTH,rgb(color)*.85,n=np.vstack([n,-n]))
    def hat(self,color,brim=.052):
        e=self.eye; y=e[1]+.052; b=Body(.007); c=(0,y+.052,e[2]+.082); b.ball(HEAD,(0,y+.03,e[2]+.082),(.088,.09,.108),melt=.006); b.ball(HEAD,(0,y+.078,e[2]+.080),(.078,.042,.096),melt=.012); b.dent((0,y-.115,0),(.5,.12,.5),melt=.002); b.dent((0,y+.135,e[2]+.082),(.012,.028,.08),melt=.012)
        for sg in(1,-1): b.dent((sg*.085,y+.12,e[2]+.0),(.03,.035,.03),melt=.012)
        t=np.arange(48)/48*2*np.pi; d=np.stack([np.sin(t),0*t,np.cos(t)],1); o=np.array([0,y,e[2]+.082]); ring=lambda k,h: o+d*[.082+brim*k,0,.102+brim*k]+np.array([0,1.,0])*(h+.010*k**2*np.abs(np.sin(t))**2-.004*k*np.abs(np.cos(t)))[:,None]; P=np.vstack([ring(0,.010),ring(.5,.009),ring(1,.009),ring(1.03,.006),ring(1,.003),ring(.5,.003),ring(0,.004)]); F=[]
        for i in range(6):
            for j in range(48): a_,b_=i*48+j,i*48+(j+1)%48; F+=[(a_,a_+48,b_),(b_,a_+48,b_+48)]
        F=np.array(F); n=normals(P,F); F=F if n[48:96,1].sum()>0 else F[:,::-1]; x=np.zeros((len(P),10)); x[:,1]=1; self.put(P,F,x,CLOTH,rgb(color)); b.dent((0,y-.06,e[2]+.082),(.078,.115,.098),melt=.002)
        self.skin(b,CLOTH,rgb(color),(-.2,y-.05,e[2]-.12),(.2,y+.16,e[2]+.28),.0046,2600); r=np.linspace(0,2*np.pi,33); self.add(tube(np.stack([np.cos(r)*.0875,y+.018+0*r,e[2]+.082+np.sin(r)*.1075],1),lambda k:.013,6,wide=np.full(33,.25)),CLOTH,rgb(color)*.45,(HEAD,HEAD,0))
    def light(self):                                                             # how open the sky is, for all that was not sculpted
        q=np.concatenate([a[0] for a in self.parts]); m=np.concatenate([a[0][a[5]].mean(1) for a in self.parts]); all=np.vstack([q,m]); new=[]
        for p,n,uv,b,c,f in self.parts: s=np.clip(.25+.85*sky(p,n,all),.25,1); e=near(len(p),f); [s:=s*.4+.6*np.bincount(np.r_[e[:,0],e[:,1]],np.r_[s[e[:,1]],s[e[:,0]]],len(p))/np.maximum(np.bincount(e.ravel(),minlength=len(p)),1) for _ in range(3)]; c=c.copy(); c[:,3]=s*255; new.append((p,n,uv,b,c,f))
        self.parts=new
    def sack(self, color):
        b = Body(.016, lambda p: noise(p, 20, 9) * .003); b.ball(TORSO, (0, 1.23, .165), (.125, .19, .075), melt=.02); b.ball(TORSO, (0, 1.13, .235), (.085, .085, .035), melt=.014); self.skin(b, CLOTH, rgb(color), (-.18, 1.0, .06), (.18, 1.46, .3), .009, 1300)
    def done(self, name, tall):
        q = [np.concatenate([p[k] for p in self.parts]) for k in range(5)]; base = np.cumsum([0] + [len(p[0]) for p in self.parts]); f = np.concatenate([p[5] + o for p, o in zip(self.parts, base)])
        if self.stoop: y = np.clip(q[0][:, 1] - 1.0, 0, 1); q[0][:, 2] -= self.stoop * y ** 1.6; q[0][:, 1] -= self.stoop * .25 * y
        if self.child: q[3][:, 1] += 65536
        return ('person.' + name, *q[:4], q[4].round(), f)

C,A,F='macrodetails/caucasian-','macrodetails/african-','macrodetails/asian-'
def mix(sex,old=0.,african=0.,asian=0.,weight=0.,thin=0.,muscle=0.,child=0.,**face):
    m={}; add=lambda n,k: m.__setitem__(n,m.get(n,0)+k) if abs(k)>1e-3 else None; ages={'old':old,'child':child,'young':1-old-child}
    for a,k in ages.items():
        for r,j in((C,1-african-asian),(A,african),(F,asian)): add(f'{r}{sex}-{a}',k*j)
        for w,j in(('maxweight',weight),('minweight',thin),('averageweight',1-weight-thin)):
            add(f'macrodetails/universal-{sex}-{a}-averagemuscle-{w}',k*j*(1-muscle)); add(f'macrodetails/universal-{sex}-{a}-maxmuscle-{w}',k*j*muscle)
    for n,k in face.items():
        n=n.replace('__','/').replace('_','-')
        for s in('l-','r-') if n.split('/')[0] in('cheek','eyes','ears') else ('',): p,q=n.split('/'); m[f'{p}/{s}{q}']=k
    return m
SMILE={'expression/units/caucasian/mouth-corner-puller':.35}
def small(n):
    p=n[1]; k=.72; q=p*k; head=p[:,1]>1.42; neck=np.array([0,1.43,.03]); q[head]=neck*k+(p[head]-neck)*.80; return (n[0],q,*n[2:])
def make(i):
    if i==0:
        a=Person(0,mix('female',old=.12,african=.08,nose__nose_hump_incr=.3,cheek__cheek_volume_incr=.4),0xe2b08a,woman=True,face=SMILE); a.iris=0x3f5a4a; a.scarf=rgb(0x2f7c86)
        a.skirt(0x2c3a5e,.16); a.top(0xf0ebe0,out=.002); a.head(0x4a3222,'scarf'); a.hands(False); a.feet(0x2a211c); a.bag(0xd9c9a4)
    if i==1:
        a=Person(1,mix('male',old=.22,weight=.22,nose__nose_hump_incr=.6,nose__nose_scale_vert_incr=.3,head__head_oval=.4),0xd9a27a,face=SMILE); a.iris=0x4a3020
        a.top(0xeef0f2); a.head(0x2c1f18,'crop',0x33241b,beard=.45); a.hands(False); a.trousers(0x23262e); a.feet(0x1a1614); a.kippa(0x31588c)
    if i==2:
        a=Person(2,mix('female',african=.38,nose__nose_width1_incr=.2,mouth__mouth_scale_vert_incr=.2),0xb47c56,woman=True,face=SMILE); a.iris=0x2e1c12
        a.top(0xc4563c,short=True,collar=False,hemline=.93); a.head(0x1c1310,'long'); a.hands(1); a.trousers(0x3a5478,wide=.7,jeans=True); a.feet(0xf0efea); a.bag(0xe6dcc4)
    if i==3:
        a=Person(3,mix('male',old=1.,weight=.25,nose__nose_volume_incr=.5,nose__nose_hump_incr=.5),0xd3a07c,stoop=.07); a.iris=0x4a5560
        a.top(0xcfd4ce,out=-.002,inner=True); a.top(0x6b5a45,open_=True,out=.011,hemline=.86,collar=False); a.ny=1.462; a.head(0xb8b2aa,'crop',0xc9c4bc,beard=.35); a.hands(False); a.trousers(0x57534b); a.feet(0x3a2a1e); a.cap(0x4d4a44)
    if i==4:
        a=Person(4,mix('male',african=.25,thin=.25,muscle=.25,nose__nose_point_width_incr=.4,head__head_rectangular=.4),0xb57d56,face=SMILE); a.iris=0x3a2616; a.barefoot=True
        a.top(0x6f8f78,short=True,collar=False,out=.004); a.head(0x241812,'curly',0x2a1c15,beard=.3); a.hands(1); a.trousers(0x8a7a5c,short=True,wide=1.25); a.feet(0x4a3322,sandal=True); a.backpack(0x37506e)
    if i==5:
        a=Person(5,mix('female',old=1.,weight=.42,nose__nose_volume_incr=.3,cheek__cheek_volume_incr=.5),0xe0b28e,woman=True,stoop=.05,face=SMILE); a.iris=0x4a4a3a
        a.skirt(0x4a4550,.3,.6); a.top(0x8a4f6a,out=.007,hemline=.87,collar=False); a.head(0xaaa6a2,'grey'); a.hands(False); a.feet(0x2a2422); a.bag(0x3f7a52)
    if i==6:
        a=Person(6,mix('female',child=1.),0xd9a27a,woman=True,child=True,face=SMILE); a.iris=0x4a3020
        a.skirt(0x4f7fa8,.46,1.0); a.top(0xe3a83c,short=True,collar=False,out=.003,hemline=.93); a.head(0x3a2418,'tail'); a.hands(1); a.feet(0xf0efea)
    if i==7:
        a=Person(7,mix('male',old=.3,thin=.12,nose__nose_scale_vert_incr=.4,nose__nose_curve_convex=.3,head__head_scale_vert_incr=.2),0xe6bd9a); a.iris=0x44505a
        a.top(0xf0f0ee,out=-.002,inner=True); a.top(0x15161a,open_=True,out=.011,hemline=.80,collar=False); a.ny=1.462; a.head(0x2a1d16,'crop',0x3a281e,beard=.6); a.beard_(0x33231a,.012); a.hands(False); a.trousers(0x15161a); a.feet(0x121010); a.hat(0x111114,.068)
    a.light(); n=a.done('body%d'%i,1); return small(n) if a.child else n
def far(piece, cell=.032):                               # the same person for the other end of the street: points in one small cube, of one stuff, one bone and nearly one colour, become one
    name, p, n, uv, e, c, f = piece; p, n, uv, e, c = (np.asarray(x, float) for x in (p, n, uv, e, c)); f = np.asarray(f)
    fine = np.where(p[:, 1:2] > p[:, 1].max() * .84, cell * .6, cell); key = np.concatenate([np.floor(p / fine), np.round(e[:, :1]), np.floor(np.mod(e[:, 1:], 32)), np.floor(c / 52)], 1).astype(int)
    _, first, group = np.unique(key, axis=0, return_index=True, return_inverse=True); group = group.ravel(); many = np.bincount(group)[:, None]; mean = lambda x: np.stack([np.bincount(group, x[:, i]) for i in range(x.shape[1])], 1) / many
    m = mean(n); m /= np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-6); g = group[f]; g = g[(g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])]; g = g[np.unique(np.sort(g, 1), axis=0, return_index=True)[1]]
    return (name.replace('body', 'far'), mean(p), m, uv[first], e[first], mean(c).round(), g)
if __name__ == '__main__':
    from multiprocessing import Pool
    with Pool(4) as pool: all = pool.map(make, range(8), 1)
    print(', '.join(f'{len(a[1])} points {len(a[6])} faces' for a in all), '|', sum(len(far(a)[6]) for a in all), 'faces of all from far |', write(all + [far(a) for a in all], 'people') // 1000, 'KB packed')
