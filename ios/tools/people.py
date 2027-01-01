# people.py : the people of Nahlaot, dressed for summer and for winter -> Data/Places/people.things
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
    def put(self,p,f,x,kind,color,faces=None,n=None,uv=None,flat=False,own=False):          # thin the mesh, take the normals and bones of the fine one
        n=normals(p,f) if n is None else n; c=np.broadcast_to(color,(len(p),3))
        if faces and len(f)>faces*1.1:
            P,F,*C=fast_simplification.simplify(p.astype(np.float32),f.astype(np.int32),target_count=faces,agg=4,return_collapses=own); P=P.astype(float)
            if own: P,F,to=fast_simplification.replay_simplification(p.astype(np.float32),f.astype(np.int32),C[0]); P=P.astype(float); n=n+0; from_=np.stack([np.bincount(to,x[:,k],len(P)) for k in range(x.shape[1])],1); tree=cKDTree(np.hstack([p,n*.12])); near_=np.hstack([P,normals(P,F)*.12])   # own: bones only from the points that became this one; a sleeve gives nothing to the hip it lies on
            d,i=tree.query(near_,3) if own else cKDTree(p).query(P,3); w=1/np.maximum(d,1e-5)**2; w/=w.sum(1,keepdims=True); g=lambda a:(a[i]*w[...,None]).sum(1); n,x,c,p,f=unit(g(n)),from_/np.maximum(from_.sum(1,keepdims=True),1e-9) if own else g(x),g(c),P,F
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
        inside=(np.abs(p[:,0])<.026)&(np.abs(p[:,1]-(e[1]-.066))<.03)&(np.abs(p[:,2]-e[2]-.061)<.039); f=f[~inside[f].any(1)]; p,f,x=tidy(p,f,x)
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
        t=t+step(.0,.015,d)*(.0016*np.sin(lay*46+4*noise(p,13,S))+.0011*np.sin(lay*95+b*30+3*noise(p,21,S+1)))*(style!='curly')
        if self.crown is not None: t=t*(.35+.65*step(.078,.094,np.linalg.norm((p-self.crown)*[1,.9,1],axis=1)))
        p=p+n*np.maximum(t,.0006)[:,None]
        if style in('grey','long'): p=relax(p,f,3)
        if style=='long' or style=='tail' : part=np.abs(p[:,0]-.012)<.0025
        c=self.hairc*(1-.3*part[:,None]) if style=='long' else self.hairc
        if self.under is not None: p,f,x=clip(p,f,x,self.under(p)-p[:,1])
        self.put(p,f,x,HAIR,c,2800 if style=='curly' else 2600 if self.under is None else 1000)
        if style=='tail':
            g=Body(.012,lambda q:.0018*np.sin(np.arctan2(q[...,0],q[...,2]-e[2]-.2)*9+q[...,1]*30)); y,z=e[1]+.045-2.2*self.back,e[2]+.185-self.back; g.ball(HEAD,(0,y,z),(.02,.02,.022)); g.cone(HEAD,(0,y-.005,z+.012),(0,y-.06,z+.04),.02,.027); g.cone(HEAD,(0,y-.06,z+.04),(.004,y-.2,z+.02),.027,.009); q=g.skin((-.06,y-.24,z-.05),(.06,y+.05,z+.1),.0045,1200); self.add(q,HAIR,self.hairc,(HEAD,HEAD,0)); r=np.linspace(0,2*np.pi,13); self.add(tube(np.stack([np.cos(r)*.019,y+.0*r,z+.012+np.sin(r)*.019],1),lambda k:.006,6),CLOTH,rgb(0xd0506a),(HEAD,HEAD,0))
        if style=='long':
            g=Body(.014,lambda q:.0032*np.sin(np.arctan2(q[...,0],q[...,2]-e[2]-.09)*17+q[...,1]*9)+.0015*noise(q,60,S))
            for s in(1,-1): g.cone(HEAD,(s*.072,e[1]+.03,e[2]+.095),(s*.082,e[1]-.10,e[2]+.10),.022,.026); g.cone(HEAD,(s*.082,e[1]-.10,e[2]+.10),(s*.088,e[1]-.27,e[2]+.085),.026,.012)
            for q in(-.05,0,.05): g.cone(HEAD,(q,e[1]+.02,e[2]+.165),(q*1.25,e[1]-.12,e[2]+.165),.034,.036); g.cone(HEAD,(q*1.25,e[1]-.12,e[2]+.165),(q*1.35,e[1]-.29+1.5*self.back,e[2]+.185-2*self.back),.036,.014)
            q=g.skin((-.15,e[1]-.33,e[2]-.0),(.15,e[1]+.1,e[2]+.26),.006,2600); self.add(q,HAIR,self.hairc,(HEAD,HEAD,0))
    def scarfs(self):
        e=self.eye; L=([-.03,.0,.03,.05,.07,.09,.12,.15,.2],[.060,.058,.050,.034,.012,-.006,-.028,-.05,-.055]); p,f,x=self.scalp(([a for a in L[0]],[b-.006 for b in L[1]])); d=x[:,-1]; x=x[:,:10]; n=normals(p,f); p,f,x=clip(p+n*(.005*step(0,.012,d))[:,None],f,x,.024-d); self.put(p,f,x,HAIR,self.hairc,700)
        p,f,x=self.scalp(L); d=x[:,-1]; x=x[:,:10]; n=normals(p,f); b=p[:,2]-e[2]; h=p[:,1]-e[1]; back=step(.06,.17,b); p=p+n*(.012+.022*back*step(-.03,.05,h))[:,None]; p=relax(p,f,14); n=normals(p,f); p=p+n*(.0032*np.sin((h*1.0-b*.75)*150+2*np.sin(p[:,0]*22))*step(0,.02,d)*(1-.4*back))[:,None]; p,f,x=hem(p,f,x,.012,.004); self.put(p,f,x,CLOTH,self.scarf,3400)
        fo=lambda q:.004*np.sin(q[...,1]*70+q[...,0]*55)+.002*noise(q,40,2); g=Body(.012,fo); y,z=e[1]-.035,e[2]+.18+self.back; g.ball(HEAD,(0,y+.01,z-.008),(.046,.042,.035)); g.cone(HEAD,(0,y-.015,z+.008),(.028,y-.2,z+.02),.018,.026,1.8); g.cone(HEAD,(0,y-.015,z+.008),(-.03,y-.15,z+.025),.017,.024,1.8); q=g.skin((-.1,y-.26,z-.07),(.1,y+.08,z+.09),.0055,2000); self.add(q,CLOTH,self.scarf,(HEAD,HEAD,0))
    def hands(self,bare):
        cut=1.27 if bare==2 else (1.24 if bare else self.wrist+.035); arm=self.x[:,3]+self.x[:,5]+(self.x[:,2]+self.x[:,4])
        for s in(-1,1): p,f,x=clip(self.p,self.f,self.x,np.where((arm>.5)&(self.p[:,0]*s>0),cut-self.p[:,1],-1)); tip=np.clip((.75-p[:,1])/.08,0,1)[:,None]; self.put(p,f,x,SKIN,self.tone*(1+tip*[.04,-.07,-.08]),2000 if bare else 1500)
    # ---- clothes
    def cloth(self,d,ease,soft,folds,sub=1):
        body=self.p,self.n,self.tree
        if self.aside: self.p=self.away(self.p,self.x[:,2:6].sum(1),self.aside); self.n=normals(self.p,self.f); self.tree=cKDTree(self.p)
        p,f,x=clip(self.p,self.f,self.x,d); hold=np.where(p[:,1]>1.36,np.clip((self.neckline(p)-p[:,1])/.05,0,1),1); p=relax(p,f,soft,hold=hold); p=self.fit(p,0.004+0*p[:,0]); n=normals(p,f); p=p+n*(ease(p)*(.35+.65*hold))[:,None]; p=relax(p,f,4,hold=hold); p,f,x=split(p,f,x,sub); n=normals(p,f); p=self.fit(p+n*folds(p,n)[:,None],.003); self.p,self.n,self.tree=body; return self.away(p,x[:,2:6].sum(1),-self.aside),f,x
    def top(self,color,short=False,collar=True,open_=False,out=0.,hemline=.90,neck=0.,buttons=True,faces=5200,inner=False):
        S=self.seed; a=self.x[:,2:6].sum(1); y=self.p[:,1]; self.wrist=.895; sl=1.205 if short else self.wrist; X,Z=self.p[:,0],self.p[:,2]
        self.ny=(1.462 if not self.woman else 1.452)+neck; ny=self.neckline(self.p); d=np.where(a>.5,y-sl,y-hemline); d=np.minimum(d,ny-y)
        if inner: d=np.minimum(d,np.where(a>.4,-1,(.13 if inner is True else inner)-np.abs(X)))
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
        N=56; gap=.13 if collar else 0; t,R=self.neck(out,gap,N)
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
    def neck(self,out,gap,N=56):                                                 # the line where a collar stands, from the front around to the front
        P,F,_=clip(self.p,self.f,self.x,np.where((self.x[:,2:6].sum(1)<.5)&(self.p[:,1]>1.36),(self.neckline(self.p)-self.p[:,1]),-1)); n=normals(P,F); u=np.unique(edges(F)); u=u[(P[u][:,1]>1.36)&(np.abs(P[u][:,0])<.12)&(np.abs(self.neckline(P[u])-P[u][:,1])<.002)]; r=P[u]+n[u]*(.004+max(out,0)); c=np.array([0,0,r[:,2].mean()]); an=np.arctan2(r[:,0],-(r[:,2]-c[2])); o=np.argsort(an); an,r=an[o],r[o]
        t=np.linspace(gap,2*np.pi-gap,N); tw=(t+np.pi)%(2*np.pi)-np.pi; R=np.stack([np.interp(tw,np.r_[an[-1]-2*np.pi,an,an[0]+2*np.pi],np.r_[r[-1:,k],r[:,k],r[:1,k]]) for k in range(3)],1)
        for k in range(3): R[2:-2,k]=np.convolve(R[:,k],np.ones(5)/5,'valid')
        return t,R
    def dye(self,p,c): return c
    rim=None
    def trousers(self,color,short=False,wide=1.,belt=None,jeans=False,under=None):
        S=self.seed; a=self.x[:,2:6].sum(1); y=self.p[:,1]; low=.52 if short else .055; d=np.where(a>.4,-1,np.minimum(1.0-y,y-low))
        def ease(p): return wide*(.004+.010*step(.9,.6,p[:,1])+(.012 if short else .016)*step(.62,.35,p[:,1])+(0 if short else .006)*step(.2,.08,p[:,1]))
        def folds(p,n):
            x_,y_,z_=p.T; ax=np.abs(x_); near=lambda c,w:np.exp(-((y_-c)/w)**2)
            return .0045*np.sin(y_*105+z_*45+3*noise(p,12,S))*near(.49,.065)*(1+.4*(z_>0))*(not short)+.0065*np.sin(y_*120+z_*50+2.5*noise(p,11,S+1))*near(.10,.05)*(not short)*(1 if under is None else .6*step(.05,.09,y_))+.0045*np.sin((y_+ax*.9)*95+2*noise(p,9,S))*near(.80,.06)*(z_<.03)+.0035*np.sin(y_*60-ax*70+2*noise(p,9,S+4))*near(.70,.09)*(z_>0)+.0035*np.sin(x_*70+y_*9+3*noise(p,6,S+6))*step(.7,.3,y_)+.0012*noise(p,34,S)
        p,f,x=self.cloth(d,ease,16,folds); f=f; q=hem(p,f,x,.016 if under is None else .010,.004); q=q if under is None else clip(*q,under+.10-q[0][:,1]); c=rgb(color)
        if jeans: g=np.exp(-((q[0][:,1]-.62)/.17)**2)*(q[0][:,2]<-.01)*.35+.2*np.exp(-((q[0][:,1]-.5)/.05)**2); c=c*(1+g[:,None]*[1.0,.8,.6])
        self.put(*q,CLOTH,c,4000 if under is None else 2700,own=under is not None); self.legs_=(p,f,x)
        if short: self.shins(.6)
        if under is not None: self.lining(p,f,.17-p[:,1],x,color,240); self.shins(.24,0x1c1c20)
    def thighs(self,p,y=.90,over=.12):                                           # cloth that hangs from the hips goes with the two legs
        x=np.zeros((len(p),10)); d=np.clip((y-p[:,1])/over,0,1); k=np.clip(.5+p[:,0]/.16,0,1); x[:,LTHIGH]=(1-k)*d; x[:,RTHIGH]=k*d; x[:,0]=1-d; return x
    def shins(self,top,tights=None):
        a=self.x[:,2:6].sum(1); p,f,x=clip(self.p,self.f,self.x,np.where(a>.4,-1,np.minimum(top-self.p[:,1],self.p[:,1]-(-.02 if self.barefoot else .05)))); self.put(p,f,x,SKIN if tights is None else CLOTH,self.tone if tights is None else rgb(tights),3000 if self.barefoot else 1300 if tights is None else int(2000*top))
    barefoot=False; under=crown=None; back=aside=0.                                    # under: no hair over this height, for there is a cap; back: how much further back hangs what hangs from the head; aside: arms held off while cloth is cut and light is measured
    def skirt(self,color,hem_=.2,flare=1.,pleats=9,legs=None,under=None):          # legs: the colour of tights; under: the hem of the coat over it
        S=self.seed; N,M=112,34; RAD,C=[],[]; r=np.random.default_rng(S); t=np.arange(N)/N*2*np.pi; dirs=np.stack([np.sin(t),np.cos(t)],1)
        ring=lambda y: self.around(y,dirs)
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
        x=self.thighs(p,.86,.3) if under is None else self.thighs(p)
        if under is not None: p,f,x=clip(p,f,x,under+.10-p[:,1])
        self.put(*hem(p,f,x,.012,.004),CLOTH,rgb(color),4600 if under is None else 1400); self.shins(hem_+.22,legs)
        if under is not None: self.lining(p,f,hem_+.25-p[:,1],x,color,250)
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
                c=np.zeros((len(P),10)); c[:,k]=1; P,F,c=split(P,F,c,1); P,F,c=hem(P,F,c,.012+high*.5,.003); self.put(P,F,c,SHOE,rgb(color),1300)
                m=base; r=around(.0,m)+.009; ring=lambda y,o: np.stack([m[0]+d[:,0]*(r+o+np.exp(-((t-np.pi)/.5)**2)*.008),np.full(44,y),m[1]+d[:,1]*(r+o+np.exp(-((t-np.pi)/.5)**2)*.008)],1); P=np.vstack([ring(.019,-.032),ring(.020,-.004),ring(.018,0),ring(.002,0),ring(0,-.004),[[m[0],0,m[1]]]]); F=[]
                for i in range(4):
                    for j in range(44): a,b=i*44+j,i*44+(j+1)%44; F+=[(a,a+44,b),(b,a+44,b+44)]
                F+=[(176+j,220,176+(j+1)%44) for j in range(44)]; F=np.array(F); n=normals(P,F)
                if (n[88:132]*np.c_[d[:,0],0*t,d[:,1]]).sum()<0: F=F[:,::-1]
                x=np.zeros((221,10)); x[:,k]=1; self.put(P,F,x,SHOE,rgb(0xe8e4da if color==0xf0efea else 0x1c1714))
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
    def kippa(self,color,lift=.0075):                                            # lies on the crown. Made before the hair, which it presses down
        e=self.eye; c=self.crown=np.array([0,e[1]+.115,e[2]+.125]); p,f,x=clip(self.p,self.f,self.x,np.where(self.x[:,1]>.5,self.p[:,1]-e[1]-.0,-1)); p,f,x=split(p,f,x,1); p,f,x=clip(p,f,x,.082-np.linalg.norm((p-c)*[1,.9,1],axis=1)); n=normals(p,f); p=relax(p+n*(lift+.0045),f,8); self.put(*hem(p,f,x,.006,.003),KNIT,rgb(color),900)
    def girth(self,t,o,at):                                                      # how far the head is from o, all around, along the band of a cap; at: the band's height for a depth
        q=self.p[(self.x[:,1]>.5)&(np.abs(self.p[:,1]-at(self.p[:,2]))<.016)]-o; a,r=np.arctan2(q[:,0],q[:,2]),np.hypot(q[:,0],q[:,2]); r=np.array([r[np.abs((a-b+np.pi)%(2*np.pi)-np.pi)<.11].max() for b in t])
        for _ in range(3): r=(np.roll(r,1)+2*r+np.roll(r,-1))/4
        return r
    def cap(self,color):                                                         # a flat cap of soft wool: wider than its band, its front lies down on a short peak
        e=self.eye; N,M=52,15; t=np.arange(N)/N*2*np.pi; d=np.stack([np.sin(t),0*t,np.cos(t)],1); front=np.clip(-d[:,2],0,1)**2; o=np.array([0,0,e[2]+.098])
        def peak(k,a): return e[1]+.0585-.009*np.sin(a)**2-k*(.012+.010*np.sin(a)**2)-.010*k*k        # how high the peak is, k of the way out
        band=self.girth(t,o,lambda z:e[1]+.052+0*z)+.0155; low=e[1]+.040+.0205*front; wide=band+.0125+.004*np.sin(t*3+1)+.023*front**2; rows=[(band-.002,low+.004),(band+.002,low),(band+.0095+.012*front,low+.006-.008*front)]
        for a in np.linspace(.10,1,M-4)*np.pi/2: c,s=np.cos(a)**(.74+.40*front),np.sin(a)**.80; rows.append((wide*c,low+.012-.019*front*(1-s)+s*(e[1]+.136-low-.012)+.20*s*(d[:,2]*wide*c-.012)))
        P=np.vstack([o*[1,0,1]+d*r[:,None]+np.stack([0*t,y,0*t],1) for r,y in rows]); f=np.array([k for i in range(len(rows)-1) for j in range(N) for a,b in[(i*N+j,i*N+(j+1)%N)] for k in((a,a+N,b),(b,a+N,b+N))]); n=normals(P,f)
        if (n[4*N:5*N]*d).sum()<0: f=f[:,::-1]
        P,f,x=split(*tidy(P,f,np.tile(np.eye(10)[1],(len(P),1))),1); h=P[:,1]-e[1]; n=normals(P,f); b=np.arctan2(P[:,0],P[:,2]-o[2]); soft=step(.045,.075,h)*step(.150,.110,h)
        P=P+n*(soft*(.0030*np.sin(b*7+h*60+2*noise(P,16,self.seed))+.0022*noise(P,34,self.seed+3)))[:,None]; P=np.where((h>.060)[:,None],self.fit(P,.0165),P); self.put(P,f,x,CLOTH,rgb(color)*(1+.14*noise(P,150,1)*noise(P,310,4))[:,None],1500)
        u=np.linspace(-1,1,21); a=u*.92; k=np.linspace(0,1,6)[:,None]*np.cos(u*np.pi/2)**.62; out=np.interp(np.pi+a,t,band)-.006+k*.056; top=np.stack([out*np.sin(a),peak(k,a),o[2]-out*np.cos(a)],-1).reshape(-1,3)
        f=np.array([k_ for i in range(5) for j in range(20) for g in[i*21+j] for k_ in((g,g+1,g+21),(g+1,g+22,g+21))]); n=normals(top,f)
        if n[:,1].sum()<0: f=f[:,::-1]; n=-n
        L=len(top); rim=np.array([k_ for g,h_ in edges(f) for k_ in((h_,g,g+L),(h_,g+L,h_+L))]); self.put(np.vstack([top,top-[0,.0045,0]]),np.vstack([f,f[:,::-1]+L,rim]),np.tile(np.eye(10)[1],(2*L,1)),CLOTH,rgb(color)*np.r_[np.full(L,.92),np.full(L,.6)][:,None],n=np.vstack([n,-n]))
    def hat(self,color,brim=.052):
        e=self.eye; y=e[1]+.052; b=Body(.007); c=(0,y+.052,e[2]+.082); b.ball(HEAD,(0,y+.03,e[2]+.082),(.088,.09,.108),melt=.006); b.ball(HEAD,(0,y+.078,e[2]+.080),(.078,.042,.096),melt=.012); b.dent((0,y-.115,0),(.5,.12,.5),melt=.002); b.dent((0,y+.135,e[2]+.082),(.012,.028,.08),melt=.012)
        for sg in(1,-1): b.dent((sg*.085,y+.12,e[2]+.0),(.03,.035,.03),melt=.012)
        t=np.arange(48)/48*2*np.pi; d=np.stack([np.sin(t),0*t,np.cos(t)],1); o=np.array([0,y,e[2]+.082]); ring=lambda k,h: o+d*[.082+brim*k,0,.102+brim*k]+np.array([0,1.,0])*(h+.010*k**2*np.abs(np.sin(t))**2-.004*k*np.abs(np.cos(t)))[:,None]; P=np.vstack([ring(0,.010),ring(.5,.009),ring(1,.009),ring(1.03,.006),ring(1,.003),ring(.5,.003),ring(0,.004)]); F=[]
        for i in range(6):
            for j in range(48): a_,b_=i*48+j,i*48+(j+1)%48; F+=[(a_,a_+48,b_),(b_,a_+48,b_+48)]
        F=np.array(F); n=normals(P,F); F=F if n[48:96,1].sum()>0 else F[:,::-1]; x=np.zeros((len(P),10)); x[:,1]=1; self.put(P,F,x,CLOTH,rgb(color)); b.dent((0,y-.06,e[2]+.082),(.078,.115,.098),melt=.002)
        self.skin(b,CLOTH,rgb(color),(-.2,y-.05,e[2]-.12),(.2,y+.16,e[2]+.28),.0046,2600); r=np.linspace(0,2*np.pi,33); self.add(tube(np.stack([np.cos(r)*.0875,y+.018+0*r,e[2]+.082+np.sin(r)*.1075],1),lambda k:.013,6,wide=np.full(33,.25)),CLOTH,rgb(color)*.45,(HEAD,HEAD,0))
    # ---- winter
    def around(self,y,dirs,w=.02,z=None):                                        # how far the trunk goes each way at this height, and from which middle
        q=self.p[(self.x[:,2:6].sum(1)<.3)&(np.abs(self.p[:,1]-y)<w)][:,[0,2]]; c=np.array([0,q[:,1].mean() if z is None else z]); return ((q-c)@dirs.T).max(0),c
    def hull(self,y,dirs,z): h,k=self.around(y,dirs,.02,z)[0],dirs@dirs.T; return np.where(k>.2,h/np.maximum(k,.2),9).min(1)   # as a cloth pulled around it
    def away(self,p,arm,a):                                                      # the arms held off the sides by the angle a. arm: how much of a point is an arm's
        if not a: return p
        s=np.sign(p[:,0]); o=np.stack([s*.145,0*s+1.37,0*s+.012],1); q=p-o; c,k=np.cos(a),np.sin(a)*s; return p*(1-arm)[:,None]+(np.stack([q[:,0]*c-q[:,1]*k,q[:,1]*c+q[:,0]*k,q[:,2]],1)+o)*arm[:,None]
    def coat(self,color,hem_=.82,out=.016,puff=0.,row=.07,slant=0.,flare=1.,v=None,wide=.060,waist=0.,snug=0.,kind=CLOTH,faces=5000):
        # A jacket or a coat. Shoulders and sleeves are cut from the skin; from the chest down it hangs from the widest place above.
        # puff: how thick the quilting is, row: how high each row of it. v: the front is open above this height, wide: how far at the neck.
        S=self.seed; N=112; X,Y,Z=self.p.T; arm=self.x[:,2:6].sum(1); t_=np.arange(N)/N*2*np.pi; dirs=np.stack([np.sin(t_),np.cos(t_)],1); zc=Z[(arm<.3)&(np.abs(Y-1.0)<.02)].mean(); base=max(hem_,.86); self.wrist=.895; self.ny=1.452 if self.woman else 1.462
        ys=np.arange(1.42,hem_-.031,-.01); T=[]; hang=np.zeros(N); fold=np.random.default_rng(S+40).uniform(0,6.28,3)
        for y in ys:
            hang=np.maximum(self.hull(max(y,.845),dirs,zc),hang-.0025); r=hang
            if self.rim is not None and y<1.: r=np.maximum(r,self.rim[0][np.argmin(np.abs(self.rim[2]-y))]+(self.rim[1][1]-zc)*dirs[:,1]+.010)
            down=np.clip((.96-y)/.45,0,1); T.append(r+out+.010-waist*np.exp(-((y-1.06)/.06)**2)+flare*(.055*down**1.15+.013*down*(np.sin(5*t_+fold[0]+.8*np.sin(2*t_+fold[1]))*.6+np.sin(8*t_+fold[2])*.4))-snug*step(hem_+.045,hem_+.005,y))
        T=np.array(T)
        for _ in range(2): T=(np.roll(T,1,1)+2*T+np.roll(T,-1,1))/4
        def hangs(y,t):                                                          # how far from its middle the coat is
            i=np.clip((ys[0]-y)/.01,0,len(ys)-1.001); j=(t%(2*np.pi))/(2*np.pi)*N; a,b=i.astype(int),j.astype(int)%N; i,j=i-a,j%1; return (T[a,b]*(1-j)+T[a,(b+1)%N]*j)*(1-i)+(T[a+1,b]*(1-j)+T[a+1,(b+1)%N]*j)*i
        self.hangs=hangs; self.open=lambda y: wide*np.clip((y-v)/(1.43-v),0,1)**.8; d=np.minimum(np.where(arm>.5,Y-self.wrist,Y-base),self.neckline(self.p)-Y)
        if v: d=np.where((Z<.02)&(arm<.5)&(Y>v),np.minimum(d,np.abs(X)-self.open(Y)),d)
        def folds(p,n):
            x_,y_,z_=p.T; ax=np.abs(x_); far=step(.185,.20,ax); near=lambda c,w:np.exp(-((y_-c)/w)**2); k=.4 if puff else 1.
            return k*(.0055*np.sin(y_*120+z_*60*np.sign(x_)+3*noise(p,12,S))*near(1.12,.075)*far+.004*np.sin(y_*140+z_*40)*near(.935,.035)*far+.0055*np.sin((ax*.75+y_*.65)*95+4*noise(p,8,S+2))*np.exp(-((ax-.16)/.05)**2)*near(1.27,.10)*(1-.5*far))+.0014*noise(p,24,S)
        self.aside=.25                                                            # so that the hip leaves no mark on the sleeve, nor a hand on the trousers
        p,f,x=self.cloth(d,lambda p:np.where(np.abs(p[:,0])>.19,.008+out*.8,.010+out),40,folds,2 if puff else 1); far=x[:,2:6].sum(1)
        low=p[:,1]<1.24; x=np.where((low&(far<.5))[:,None],x*[1,1,0,0,0,0,1,1,1,1],np.where((low&(far>=.5))[:,None],x*[0,0,1,1,1,1,0,0,0,0],x)); x=x/x.sum(1,keepdims=True)   # under the armpit an arm and the trunk share nothing
        trunk=1-np.clip(x[:,2:6].sum(1)*2.5,0,1); t=np.arctan2(p[:,0],p[:,2]-zc); r=np.hypot(p[:,0],p[:,2]-zc); g=step(1.40,1.25,p[:,1])*trunk; r2=r*(1-g)+hangs(p[:,1],t)*g; p=np.stack([np.sin(t)*r2,p[:,1],zc+np.cos(t)*r2],1); low=step(1.16,1.08,p[:,1])*trunk; m=low>0; on=lambda y,t: np.stack([np.sin(t)*hangs(y,t),y,zc+np.cos(t)*hangs(y,t)],1)
        b=edges(f); b=b[(p[b][:,:,1]<base+.028).all(1)&(x[b][:,:,2:6].sum((1,2))<.5)]; to=dict(b.tolist()); a=[b[0,0]]   # the edge at the hips, once around
        while to[a[-1]]!=a[0]: a.append(to[a[-1]])
        assert len(a)==len(b),'one ring at the hips'; a=np.array(a); K=len(a); t=np.unwrap(np.arctan2(p[a,0],p[a,2]-zc)); u=np.arange(K)*2*np.pi/K; p[a]=on(np.full(K,base),(u+(np.sort(t)-u).mean())[::1 if t[-1]>t[0] else -1])
        for _ in range(40): p=relax(p,f,3,hold=low); p[m]=on(p[m,1],np.arctan2(p[m,0],p[m,2]-zc))   # over the hollow of the back it goes straight, and its points spread evenly
        g=(step(1.0,.93,p[:,1])*trunk)[:,None]; x=x*(1-g)+self.thighs(p)*g
        if hem_<base:                                                             # the skirt of the coat goes on from the same points, so there is no seam
            M=max(2,int((base-hem_)/(.009 if puff else .015))); y0,t=p[a,1],np.unwrap(np.arctan2(p[a,0],p[a,2]-zc)); P,F,u=[p],[f],a
            for k in range(1,M+1): P.append(on(y0+(hem_-y0)*k/M,t)); w=len(p)+(k-1)*K+np.arange(K); F+=[np.stack([np.roll(u,-1),u,w],1),np.stack([np.roll(u,-1),w,np.roll(w,-1)],1)]; u=w
            x=np.vstack([x,self.thighs(np.vstack(P[1:]))]); p,f=np.vstack(P),np.vstack(F)
        if puff:
            n=normals(p,f); far=np.clip(x[:,2:6].sum(1)*2,0,1); s_=np.abs(np.sin(np.pi*(p[:,1]+slant*np.abs(p[:,0])*(1-far))/row)); t=np.arctan2(p[:,0],p[:,2]-zc); keep=step(1.47,1.40,p[:,1])*(1-.25*far)*np.where((p[:,2]<zc)&(far<.8),step(.005,.020,np.abs(p[:,0])),1); p=p+n*(keep*(puff*(s_**.6-.4)+puff*.2*np.sin(t*38+3*noise(p,18,S))*(1-s_)**1.5))[:,None]
        self.cut=(p,f,x,zc); u=np.unique(f[(x[f][:,:,2:6].sum(2)<.35).all(1)]); self.on=(p[u],normals(p,f)[u],x[u],cKDTree(p[u])); q=hem(p,f,x,.014,.005); self.put(*q,kind,self.dye(q[0],rgb(color)),faces,own=True); self.lining(p,f,np.where(x[:,2:6].sum(1)<.4,hem_+(.22 if hem_<base else .10)-p[:,1],-1),x,color,350 if hem_<.8 else 200); self.lining(p,f,np.where(x[:,2:6].sum(1)>.6,self.wrist+.06-p[:,1],-1),x,color,160)
    def lining(self,p,f,d,x,color,faces): p,f,x=clip(p-normals(p,f)*.009,f,x,np.minimum(d,p[:,1]-p[d>0,1].min()-.007)); self.put(p,f[:,::-1],x,CLOTH,rgb(color)*.4,faces)   # a hem that swings shows its inside, and so do a cuff and a trouser leg
    def lay(self,color,g,lift=.004,kind=CLOTH,turn=.003,leg=None):               # a piece laid on the trunk of the coat. g: rows of points near it; lift: how far it stands off, one for each point; leg: the column whose bones the row takes, for what lies over the middle
        M,N=g.shape[:2]; q=g.reshape(-1,3); p,n,x,t=self.on; d,i=t.query(q,4); w=1/np.maximum(d,1e-4)**2; w/=w.sum(1,keepdims=True); mean=lambda a:(a[i]*w[...,None]).sum(1); n=unit(mean(n)); q=q+n*(((mean(p)-q)*n).sum(1)+np.broadcast_to(lift,(M,N)).ravel())[:,None]; x=mean(x); x=x if leg is None else np.repeat(x.reshape(M,N,-1)[:,leg],N,0)
        f=np.array([k for i in range(M-1) for j in range(N-1) for a in[i*N+j] for k in((a,a+N,a+1),(a+1,a+N,a+N+1))]); f=f if (normals(q,f)*n).sum()>0 else f[:,::-1]; self.put(*hem(q,f,x,turn,.0025),kind,rgb(color))
    def front(self,x,y): p=self.on[0]; q=p[p[:,2]<self.cut[3]]; return np.stack([x,y,q[cKDTree(q[:,:2]).query(np.stack([x,y],-1).reshape(-1,2))[1],2].reshape(np.shape(x))],-1)   # the points of the coat's front at x, y
    def zip_(self,color,low,top):                                                # the zip down the middle, and two pockets
        g=np.meshgrid([-.0045,.0045],np.linspace(top,low,46)); self.lay(color,self.front(*g),.003,SHOE,leg=0)
        for s in(1,-1): u,y=np.meshgrid([-.0035,.0035],np.linspace(.06,-.06,8)); self.lay(color,self.front(s*(.112-.28*y)+u,.955+y),.0045,SHOE)
    def buttoned(self,color,top,low,side,hem_):                                  # one front lies over the other, with its buttons, and two pockets with flaps. side: 1 a man's coat, -1 a woman's
        x,y=np.meshgrid(np.array([-.040,-.020,-.004,.013,.030])*side,np.linspace(top+.055,hem_+.003,30)); x=np.where(y>top,np.sign(x)*np.maximum(np.abs(x),np.minimum(self.open(y)+.002,.03)),x); self.lay(color,self.front(x,y),np.array([-.0050,.0028,.0040,.0042,.0042]),leg=3)
        for y in np.arange(top-.012,low,-.108): q=self.front(np.array([side*.010]),np.array([y]))[0]-[0,0,.0052]; k=self.thighs(q[None])[0]; b=LTHIGH if side<0 else RTHIGH; self.add(globe(q,(.0105,.0105,.0035),12,5),SHOE,rgb(color)*.35+.004,(TORSO,b,k[b]))
        for s in(1,-1): u,h=np.meshgrid(np.linspace(-.042,.042,7),[.014,.004,-.010]); self.lay(color,self.front(s*(.118+u),.945-.10*u+h),.0048)
    def belt(self,color,y=1.06):
        t,h=np.meshgrid(np.linspace(0,2*np.pi,49),[.017,0,-.017]); r=self.hangs(np.full(t.size,y),t.ravel()).reshape(t.shape); self.lay(color,np.stack([np.sin(t)*r,y+h,self.cut[3]+np.cos(t)*r],-1),.0052); x,h=np.meshgrid([-.021,.021],[.022,-.022]); self.lay(0x8a7a5a,self.front(x,y+h),.0085,SHOE)
    def straps(self,color):                                                      # of a rucksack, over a coat: over the shoulders, down the chest and back under the arms
        for s in(1,-1):
            c=np.array([(.070,1.37,.16),(.086,1.43,.08),(.094,1.46,.00),(.098,1.38,-.09),(.106,1.27,-.13),(.128,1.15,-.12),(.158,1.09,-.05),(.160,1.07,.03),(.125,1.07,.11),(.05,1.09,.17)])*[s,1,1]; k=np.linspace(0,len(c)-1,46); q=np.stack([np.interp(k,range(len(c)),c[:,j]) for j in range(3)],1)
            for _ in range(6): q[1:-1]=(q[:-2]+2*q[1:-1]+q[2:])/4
            p,n,x,t=self.on; i=t.query(q,9)[1]; q,n=p[i].mean(1),unit(n[i].mean(1)); w=unit(np.cross(n,np.gradient(q,axis=0))); self.lay(color,np.stack([q+w*h for h in(-.023,-.016,0,.016,.023)],1),np.array([.0015,.0065,.0075,.0065,.0015]))
    def roll(self,color,rows,kind=CLOTH,ends=False,smooth=0):                             # a collar: lines around the neck, from inside the coat over the top and down again
        M,N=len(rows),len(rows[0]); p=np.vstack(rows); f=np.array([k for i in range(M-1) for j in range(N-1) for a in[i*N+j] for k in((a,a+N,a+1),(a+1,a+N,a+N+1))]); n=normals(p,f); o=[(r-r.mean(0))*[1,0,1] for r in rows]; k=int(np.argmax([np.linalg.norm(a,axis=1).mean() for a in o]))   # its widest line looks out
        if (n[k*N:(k+1)*N]*o[k]).sum()<0: f=f[:,::-1]
        x=lambda q:np.tile(np.eye(10)[0],(len(q),1)); p,f,_=split(p,f,x(p),smooth); self.put(p,f,x(p),kind,rgb(color),950)
        for j in (0,N-1) if ends else (): q=np.array([r[j] for r in rows]); f=np.array([(0,i,i+1) for i in range(1,M-1)]); f=np.vstack([f,f[:,::-1]]); self.put(q,f,x(q),kind,rgb(color)*.9,n=np.tile([0,0,-1.],(M,1)))
    def stand(self,color,gap=0.,high=1.,kind=CLOTH):                             # a padded collar that stands; open in front it leaves room for a shirt's
        t,R=self.neck(.019 if gap else .006,gap); o=np.stack([np.sin(t),0*t,-np.cos(t)],1); rows=[R+o*w+[0,h*high,0] for h,w in((-.024 if gap else -.014,.002),(.002,.011),(.014,.0135),(.024,.0115),(.036,.0130),(.047,.0090),(.052,.0025),(.047,-.0035),(.024,-.0045),(-.008,-.0035))]; self.roll(color,rows,kind,gap>0)
        if not gap: self.add(tube(np.array([r[0]-[0,0,.0012] for r in rows[1:7]]),lambda k:.0034,6),SHOE,rgb(0x2a2a2c),(TORSO,TORSO,0))
    def hood(self,color,kind=CLOTH):                                             # a hood thrown back: it rises from the zip, stands open around the neck and hangs down behind
        self.stand(color,high=.7,kind=kind); t,R=self.neck(.012,.10,61); b=(.5-.5*np.cos(t))[:,None]; o=np.stack([np.sin(t),0*t,-np.cos(t)],1); up=np.array([0,1.,0]); fold=(.004*np.sin(t*7+1)+.003*np.sin(t*12+2))[:,None]*b
        rows=[(-.012+0*b,.000+.004*b),(.018+.010*b,.000+.008*b),(.036+.022*b,.004+.020*b),(.041+.027*b,.010+.032*b),(.034+.022*b,.016+.044*b),(.016-.002*b,.018+.056*b**1.5),(.002-.045*b**2,.016+.058*b**1.5),(-.008-.090*b**3,.012+.044*b**2),(-.014-.112*b**3,.004+.022*b**2)][::-1]
        self.roll(color,[R+up*h+o*(w+fold*min(1,(8-i)/3)) for i,(h,w) in enumerate(rows)],kind,smooth=1)
    def lapels(self,color,v):                                                    # the turned collar of a wool coat, and two lapels that lie on the chest
        t,R=self.neck(.007,.80,33); o=np.stack([np.sin(t),0*t,-np.cos(t)],1); self.roll(color,[R+o*w+[0,h,0] for h,w in((-.012,-.002),(.012,-.006),(.028,-.007),(.035,-.002),(.032,.007),(.018,.015),(.000,.020))],ends=True)
        k=np.linspace(0,1,7); tip=np.exp(-((np.minimum(t,2*np.pi-t)-.80)/.22)**2); self.lay(color,np.stack([R+o*(.016+(.050+.012*tip)*q)[:,None]+np.stack([0*t,.006-(.030+.030*tip)*q,0*t-.020*tip*q],1) for q in k]),np.array([.0135,.0125,.0105,.0085,.0070,.0060,.0055])[:,None])
        for s in(1,-1): u,k=np.meshgrid(np.linspace(0,1,7),np.linspace(0,1,13)); y=v-.004+(1.378-v+.012)*k; w=.006+.082*k**.8; self.lay(color,self.front(s*(self.open(y)-.003+w*u),y+.024*u*k**2),.0050+.0040*(1-u)**2)
    def wrap(self,color,ends=2):                                                 # a knitted scarf once around the neck; ends: how many hang in front, 0: tucked into the coat
        S=self.seed; t,R=self.neck(.010,0,41); o=np.stack([np.sin(t),0*t,-np.cos(t)],1); hangs=lambda q:step(1.405,1.375,q[...,1])*step(-.07,-.10,q[...,2]); b=Body(.009,lambda q:(1-hangs(q))*(.0019*np.sin(q[...,1]*190+3.2*np.sin(np.arctan2(q[...,0],q[...,2]+.01)*2+1+S)+2.2*noise(q,17,S))+.0022*noise(q*[.5,1.6,.5],42,S))+hangs(q)*(.0013*np.sin(q[...,0]*430+noise(q,20,S))+.0016*noise(q,26,S)))
        for C,r in((R+o*.013+np.stack([0*t,.016+.008*np.cos(t+.7),0*t],1),.023),(R+o*.006+np.stack([0*t,.040+.006*np.sin(t+S),0*t],1),.016)): [b.cone(TORSO,C[i],C[i+1],r,r) for i in range(40)]
        q=self.cut[0] if ends else self.p; q=q[q[:,2]<self.cut[3]]; near_=cKDTree(q[:,:2])
        for k in range(max(1,ends)):
            x0=(.040,-.036)[k] if ends else 0; low=(1.13,1.21)[k] if ends else 1.24; a=None
            for y in np.linspace(1.425,low,9): c=np.array([x0*(1+.35*(1.425-y)/.3),y,q[near_.query((x0,y),12)[1],2].min()-(.012 if ends else .008)]); a is not None and b.cone(TORSO,a,c,.0100 if ends else .0115,.0100 if ends else .0115,2.9 if ends else 3.6); a=c
        self.skin(b,KNIT,rgb(color),(-.17,1.05,self.cut[0][:,2].min()-.06),(.17,1.60,.17),.0062,1800)
    def knitted(self,color,bobble=None):                                         # a knitted cap with a turned edge, over the tops of the ears
        e=self.eye; N,ribs=132,33; t=np.arange(N)/N*2*np.pi; d=np.stack([np.sin(t),0*t,np.cos(t)],1); low=lambda z:e[1]+.038-.36*(z-e[2]); o=np.array([0,0,e[2]+.095]); band=self.girth(t,o,lambda z:low(z)+.014); top=self.p[:,1].max()+.031
        rows=[(band+w,h) for w,h in((-.012,.016),(.004,.006),(.0125,.0),(.0155,.006),(.0165,.022),(.0160,.040),(.0135,.046),(.0115,.047))]; P=[o*[1,0,1]+d*r[:,None]+np.stack([0*t,low(o[2]+np.cos(t)*r)+h,0*t],1) for r,h in rows]
        for a in np.linspace(0,1,13)[1:]*np.pi/2: r=(band+.0115)*np.cos(a)**.96; y=low(o[2]+np.cos(t)*(band+.01))+.047; P.append(o+d*r[:,None]+np.stack([0*t,y+(top-y)*np.sin(a),0*t+.014*np.sin(a)],1))
        M=len(P); P=np.vstack(P); f=np.array([k for i in range(M-1) for j in range(N) for a,b in[(i*N+j,i*N+(j+1)%N)] for k in((a,a+N,b),(b,a+N,b+N))]); n=normals(P,f)
        if (n[3*N:4*N]*d).sum()<0: f=f[:,::-1]; n=-n
        i=np.repeat(np.arange(M),N); P=P+n*(.0014*np.cos(ribs*np.tile(t,M))*(i>1)*np.clip((M-1-i)/5,0,1)+.0016*noise(P,26,self.seed)*(i>7))[:,None]; P=np.where((i>7)[:,None],self.fit(P,.011),P); self.put(*tidy(P,f,np.tile(np.eye(10)[1],(len(P),1))),KNIT,rgb(color),2100); self.under=lambda p:low(p[:,2])+.010
        if bobble: b=Body(.01,lambda q:.0045*noise(q,95,3)); b.ball(HEAD,(0,top+.024,o[2]+.014),(.036,.034,.036)); self.skin(b,KNIT,rgb(bobble),(-.06,top-.03,o[2]-.05),(.06,top+.075,o[2]+.08),.005,800)
    def light(self):                                                             # how open the sky is, for all that was not sculpted
        arm=lambda l:(l>1)&(l<6); at=[self.away(a[0],arm(a[3][:,1]%32)*(1-k)+arm(a[3][:,1]//32%32)*k,self.aside) for a in self.parts for k in[a[3][:,1]//1024/63]]; q=np.concatenate(at); m=np.concatenate([p[a[5]].mean(1) for p,a in zip(at,self.parts)]); all=np.vstack([q,m]); new=[]
        for q,(p,n,uv,b,c,f) in zip(at,self.parts): s=np.clip(.25+.85*sky(q,n,all),.25,1); e=near(len(p),f); [s:=s*.4+.6*np.bincount(np.r_[e[:,0],e[:,1]],np.r_[s[e[:,1]],s[e[:,0]]],len(p))/np.maximum(np.bincount(e.ravel(),minlength=len(p)),1) for _ in range(3)]; c=c.copy(); c[:,3]=s*255; new.append((p,n,uv,b,c,f))
        self.parts=new
    def sack(self, color, over=0.):
        b = Body(.016, lambda p: noise(p, 20, 9) * .003); b.ball(TORSO, (0, 1.23, .165 + over), (.125, .19, .075), melt=.02); b.ball(TORSO, (0, 1.13, .235 + over), (.085, .085, .035), melt=.014); self.skin(b, CLOTH, rgb(color), (-.18, 1.0, .06), (.18, 1.46, .3 + over), .009, 1300)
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
def make(i,winter=False):
    if i==0:
        a=Person(0,mix('female',old=.12,african=.08,nose__nose_hump_incr=.3,cheek__cheek_volume_incr=.4),0xe2b08a,woman=True,face=SMILE); a.iris=0x3f5a4a; a.scarf=rgb(0x2f7c86)
        if winter: a.back=.022; a.skirt(0x2c3a5e,.16,legs=0x24222a,under=.52); a.top(0xf0ebe0,out=-.002,inner=.085,hemline=1.15,faces=600,buttons=False); a.coat(0x8a6a48,.52,.013,v=1.29,waist=.014,flare=.55); a.lapels(0x8a6a48,1.29); a.buttoned(0x8a6a48,1.27,.70,-1,.52); a.belt(0x5a4028); a.head(0x4a3222,'scarf'); a.hands(False); a.feet(0x2a211c,high=.05); a.bag(0xd9c9a4)
        else: a.skirt(0x2c3a5e,.16); a.top(0xf0ebe0,out=.002); a.head(0x4a3222,'scarf'); a.hands(False); a.feet(0x2a211c); a.bag(0xd9c9a4)
    if i==1:
        a=Person(1,mix('male',old=.22,weight=.22,nose__nose_hump_incr=.6,nose__nose_scale_vert_incr=.3,head__head_oval=.4),0xd9a27a,face=SMILE); a.iris=0x4a3020
        if winter: a.top(0xeef0f2,out=-.002,inner=.085,hemline=1.15,faces=600,buttons=False); a.coat(0x27324a,.82,.013,v=1.30,wide=.036); a.stand(0x27324a,.50); a.zip_(0x1c1e22,.82,1.33); a.ny=1.462; a.kippa(0x31588c); a.head(0x2c1f18,'crop',0x33241b,beard=.45); a.hands(False); a.trousers(0x23262e,under=.80); a.feet(0x1a1614)
        else: a.top(0xeef0f2); a.kippa(0x31588c); a.head(0x2c1f18,'crop',0x33241b,beard=.45); a.hands(False); a.trousers(0x23262e); a.feet(0x1a1614)
    if i==2:
        a=Person(2,mix('female',african=.38,nose__nose_width1_incr=.2,mouth__mouth_scale_vert_incr=.2),0xb47c56,woman=True,face=SMILE); a.iris=0x2e1c12
        if winter: a.back=.024; a.coat(0xb07a24,.80,.016,puff=.010,row=.072,snug=.012); a.stand(0xb07a24); a.zip_(0x2a2a2c,.80,1.41); a.head(0x1c1310,'long'); a.hands(False); a.trousers(0x2f4260,wide=.7,jeans=True,under=.80); a.feet(0x1d1917,high=.05); a.bag(0xe6dcc4)
        else: a.top(0xc4563c,short=True,collar=False,hemline=.93); a.head(0x1c1310,'long'); a.hands(1); a.trousers(0x3a5478,wide=.7,jeans=True); a.feet(0xf0efea); a.bag(0xe6dcc4)
    if i==3:
        a=Person(3,mix('male',old=1.,weight=.25,nose__nose_volume_incr=.5,nose__nose_hump_incr=.5),0xd3a07c,stoop=.07); a.iris=0x4a5560
        if winter: a.top(0xcfd4ce,out=-.002,inner=.085,hemline=1.15,faces=600,buttons=False); a.coat(0x3b3d42,.74,.014,v=1.24); a.lapels(0x3b3d42,1.24); a.buttoned(0x3b3d42,1.22,.86,1,.74); a.wrap(0x6e2a2c,ends=0); a.ny=1.462; a.head(0xb8b2aa,'crop',0xc9c4bc,beard=.35); a.hands(False); a.trousers(0x57534b,under=.80); a.feet(0x3a2a1e); a.cap(0x4d4a44)
        else: a.top(0xcfd4ce,out=-.002,inner=True); a.top(0x6b5a45,open_=True,out=.011,hemline=.86,collar=False); a.ny=1.462; a.head(0xb8b2aa,'crop',0xc9c4bc,beard=.35); a.hands(False); a.trousers(0x57534b); a.feet(0x3a2a1e); a.cap(0x4d4a44)
    if i==4:
        a=Person(4,mix('male',african=.25,thin=.25,muscle=.25,nose__nose_point_width_incr=.4,head__head_rectangular=.4),0xb57d56,face=SMILE); a.iris=0x3a2616; a.barefoot=True
        if winter: a.barefoot=False; a.coat(0x2c3034,.82,.015); a.hood(0x2c3034); a.zip_(0x8a8c90,.82,1.41); a.knitted(0x8c4a26); a.head(0x241812,'crop',0x2a1c15,beard=.3); a.hands(False); a.trousers(0x7a6a4e,under=.80); a.feet(0x6a4a2c,high=.05); a.sack(0x37506e,.024); a.straps(0x2a3c54)
        else: a.top(0x6f8f78,short=True,collar=False,out=.004); a.head(0x241812,'curly',0x2a1c15,beard=.3); a.hands(1); a.trousers(0x8a7a5c,short=True,wide=1.25); a.feet(0x4a3322,sandal=True); a.backpack(0x37506e)
    if i==5:
        a=Person(5,mix('female',old=1.,weight=.42,nose__nose_volume_incr=.3,cheek__cheek_volume_incr=.5),0xe0b28e,woman=True,stoop=.05,face=SMILE); a.iris=0x4a4a3a
        if winter: a.skirt(0x4a4550,.3,.6,legs=0x2e2a30,under=.55); a.coat(0x5a3048,.55,.016,puff=.009,row=.085,slant=.35,flare=.45); a.stand(0x5a3048); a.zip_(0x2a2028,.565,1.41); a.wrap(0xc9b08a); a.head(0xaaa6a2,'grey'); a.hands(False); a.feet(0x2a2422,high=.05); a.bag(0x3f7a52)
        else: a.skirt(0x4a4550,.3,.6); a.top(0x8a4f6a,out=.007,hemline=.87,collar=False); a.head(0xaaa6a2,'grey'); a.hands(False); a.feet(0x2a2422); a.bag(0x3f7a52)
    if i==6:
        a=Person(6,mix('female',child=1.),0xd9a27a,woman=True,child=True,face=SMILE); a.iris=0x4a3020
        if winter: a.back=.04; a.coat(0x9c2a2a,.80,.018,puff=.011,row=.085,snug=.012,faces=4600); a.stand(0x9c2a2a); a.zip_(0x2a2a2c,.80,1.41); a.wrap(0xd8d2c4,ends=1); a.knitted(0xd8d2c4,bobble=0x9c2a2a); a.head(0x3a2418,'tail'); a.hands(False); a.trousers(0x2c3850,wide=.8,jeans=True,under=.80); a.feet(0x5a3a28,high=.05)
        else: a.skirt(0x4f7fa8,.46,1.0); a.top(0xe3a83c,short=True,collar=False,out=.003,hemline=.93); a.head(0x3a2418,'tail'); a.hands(1); a.feet(0xf0efea)
    if i==7:
        a=Person(7,mix('male',old=.3,thin=.12,nose__nose_scale_vert_incr=.4,nose__nose_curve_convex=.3,head__head_scale_vert_incr=.2),0xe6bd9a); a.iris=0x44505a
        if winter: a.top(0xf0f0ee,out=-.002,inner=.085,hemline=1.15,faces=600,buttons=False); a.coat(0x17181c,.50,.014,v=1.24); a.lapels(0x17181c,1.24); a.buttoned(0x17181c,1.22,.74,1,.50); a.ny=1.462; a.head(0x2a1d16,'crop',0x3a281e,beard=.6); a.beard_(0x33231a,.012); a.hands(False); a.trousers(0x15161a,under=.80); a.feet(0x121010); a.hat(0x111114,.068)
        else: a.top(0xf0f0ee,out=-.002,inner=True); a.top(0x15161a,open_=True,out=.011,hemline=.80,collar=False); a.ny=1.462; a.head(0x2a1d16,'crop',0x3a281e,beard=.6); a.beard_(0x33231a,.012); a.hands(False); a.trousers(0x15161a); a.feet(0x121010); a.hat(0x111114,.068)
    a.light(); return a
def far(piece, cell=.032):                               # the same person for the other end of the street: points in one small cube, of one stuff, one bone and nearly one colour, become one
    name, p, n, uv, e, c, f = piece; p, n, uv, e, c = (np.asarray(x, float) for x in (p, n, uv, e, c)); f = np.asarray(f)
    fine = np.where(p[:, 1:2] > p[:, 1].max() * .84, cell * .6, cell); key = np.concatenate([np.floor(p / fine), np.round(e[:, :1]), np.floor(np.mod(e[:, 1:], 32)), np.floor(c / 52)], 1).astype(int)
    _, first, group = np.unique(key, axis=0, return_index=True, return_inverse=True); group = group.ravel(); many = np.bincount(group)[:, None]; mean = lambda x: np.stack([np.bincount(group, x[:, i]) for i in range(x.shape[1])], 1) / many
    m = mean(n); m /= np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-6); g = group[f]; g = g[(g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])]; g = g[np.unique(np.sort(g, 1), axis=0, return_index=True)[1]]
    return (name, mean(p), m, uv[first], e[first], mean(c).round(), g)
def packed(piece):                                         # places to an eighth of a millimetre, and neighbours side by side in the file: nothing to see, and a fifth smaller
    name, p, n, uv, e, c, f = piece; p, uv = (np.round(np.asarray(x, float) * 8192) / 8192 for x in (p, uv)); f = np.asarray(f); q = ((p[f].mean(1) - p.min(0)) / .02).astype(int)
    f = f[np.argsort(sum((q[:, j] >> b & 1) << 3 * b + j for b in range(7) for j in range(3)), kind='stable')]; old, first = np.unique(f, return_index=True); old = old[np.argsort(first)]; new = np.zeros(len(p), int); new[old] = np.arange(len(old))
    return (name, p[old], n[old], uv[old], e[old], c[old], new[f])
def dressed(i):                                            # one person for the whole year: what both halves of it show is kept once, in summer's light, and beside it the clothes of each
    a, b = make(i), make(i, True); mark = lambda q: tuple(np.asarray(x).tobytes() for x in (q[0], q[3], q[4][:, :3], q[5])); inA, inB = ({mark(q) for q in x.parts} for x in (a, b))
    def some(x, name, keep=lambda m: True): all = x.parts; x.parts = [q for q in all if keep(mark(q))]; n = x.done(name + str(i), 1); x.parts = all; return small(n) if x.child else n
    near = some(a, 'body', lambda m: m in inB), some(a, 'summer', lambda m: m not in inB), some(b, 'winter', lambda m: m not in inA)
    return [packed(n) for n in (*near, far(some(a, 'summerfar')), far(some(b, 'winterfar'), .035))]
if __name__ == '__main__':
    from multiprocessing import Pool
    with Pool(4) as pool: all = pool.map(dressed, range(8), 1)
    n = np.array([[len(piece[6]) for piece in one] for one in all]); print('triangles near, in summer', n[:, 0] + n[:, 1], 'in winter', n[:, 0] + n[:, 2], 'the same in both', n[:, 0], '| far', n[:, 3].sum(), n[:, 4].sum())
    print(write([piece for one in all for piece in one], 'people', bumps=False) // 1000, 'KB packed')   # PeopleBodies.swift takes the clothes by the day of the year
