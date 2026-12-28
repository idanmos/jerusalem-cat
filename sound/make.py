"""All the recorded sound of the game, made from numbers alone: python3 make.py
Writes music.mp3, birds.mp3 and wind.mp3 into ../s . Needs numpy, scipy and ffmpeg. No samples, no other people's work."""
import numpy as np, subprocess, sys, pathlib
from scipy.signal import lfilter, fftconvolve, butter, sosfilt
SR=44100; OUT=pathlib.Path(__file__).resolve().parent.parent/'s'; rng=np.random.default_rng(11); PI2=2*np.pi
hz=lambda m:440*2**((m-69)/12)
def save(name,o,rate):
    p=subprocess.run(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar',str(SR),'-ac','2','-i','-','-codec:a','libmp3lame','-b:a',rate,str(OUT/name)],input=o.astype('<f4').tobytes()); assert p.returncode==0
    print(name,round(len(o)/SR,1),'s  rms',round(20*np.log10(np.sqrt(np.mean(o**2))),1),'dB  peak',round(float(np.abs(o).max()),2))

# ---------- the song: 110 beats a minute, D minor, with the bright C sharp of the market at every turn ----------
def music():
    B=60/110; BARS=48; N=int(round(BARS*4*B*SR)); tail=SR*4
    bus={k:np.zeros((2,N+tail)) for k in('drum','duck','lead')}; send=np.zeros((2,N+tail)); echo=np.zeros((2,N+tail))
    def put(x,t,g,pan=0,to='lead',wet=.15,ec=0):
        i=int(max(0,t)*SR); a=np.array([np.cos((pan+1)*np.pi/4),np.sin((pan+1)*np.pi/4)])[:,None]*g*x; n=a.shape[1]
        bus[to][:,i:i+n]+=a; send[:,i:i+n]+=a*wet
        if ec: echo[:,i:i+n]+=a*ec
    T=lambda d:np.arange(int(d*SR))/SR
    def fade(y,a=.004,r=.03): a=max(1,int(a*SR)); r=int(r*SR); y[:a]*=np.linspace(0,1,a); y[-r:]*=np.linspace(1,0,r); return y
    def string(m,d,bright):  # a plucked string, close to an oud
        n=SR/hz(m); k=int(n-.5); fr=n-.5-k; ex=lfilter([bright],[1,-(1-bright)],rng.uniform(-1,1,k)); ex-=.7*np.roll(ex,int(k*.17)); x=np.zeros(int(d*SR)); x[:k]=ex
        g=.996**(110/hz(m)*.6+.4); a=np.zeros(k+3); a[0]=1; a[k]-=g*.5*(1-fr); a[k+1]-=g*.5; a[k+2]-=g*.5*fr; y=fade(lfilter([1],a,x),.001,.1); return y/np.abs(y).max()
    def saw(m,d,cut,drop=0,det=0): # harmonics one by one, so nothing whistles
        t=T(d); f=hz(m)*2**(det/1200); y=np.zeros_like(t); K=int(min(28,9000/f)); ph=rng.uniform(0,PI2)
        for k in range(1,K+1): y+=np.sin(PI2*f*k*t+ph*k)/k/(1+(k*f/cut)**3)*np.exp(-t*k*drop)
        return y
    def lead(m,d): t=T(d+.12); vib=1+.005*np.sin(PI2*5.4*t)*np.clip((t-.18)*4,0,1); ph=PI2*np.cumsum(hz(m)*vib)/SR; y=np.sin(ph+1.3*np.exp(-t*7)*np.sin(ph*2))+.3*np.sin(2*ph)+.12*np.sin(3*ph); return fade(y*(.55+.45*np.exp(-t*4)),.01,.1)
    def keys(m,d): t=T(d); f=hz(m); return fade(np.sin(PI2*f*t+1.5*np.exp(-t*9)*np.sin(PI2*f*2*t)+.35*np.exp(-t*24)*np.sin(PI2*f*7*t))*np.exp(-t*3.2),.003,.05)
    def kick(): t=T(.34); return np.sin(PI2*(47*t+105*(1-np.exp(-t*34))/34))*np.exp(-t*9.5)*np.minimum(1,t*900)
    def noise(d,lo,hi,dec): t=T(d); return sosfilt(butter(2,[lo,hi],'band',fs=SR,output='sos'),rng.normal(size=len(t)))*np.exp(-t*dec)
    def clap(): y=np.zeros(int(.3*SR)); [np.add.at(y,np.arange(int(o*SR),int(o*SR)+int(.2*SR)),noise(.2,900,4200,70 if o<.02 else 21)) for o in(0,.011,.023)]; return y
    def drumhead(f,dec,snap): t=T(.22); return np.sin(PI2*(f*t+f*.25*(1-np.exp(-t*40))/40))*np.exp(-t*dec)+snap*noise(.22,2200,8000,75)
    Dm,Bb,F,C,Gm,A7=([53,57,60,64],38),([53,57,58,62],34),([53,57,60,67],41),([52,55,60,62],36),([53,55,58,62],43),([52,55,57,61],33)
    VA=[Dm,Bb,F,C]; VB=[Gm,Dm,Bb,A7]
    hookA=[[(0,69,.75),(.75,72,.25),(1,74,1),(2.5,72,.5),(3,69,.5),(3.5,67,.5)],[(0,65,.75),(.75,67,.25),(1,69,1),(2.5,67,.5),(3,65,1)],[(0,69,.75),(.75,72,.25),(1,77,1),(2.5,76,.5),(3,74,.5),(3.5,72,.5)],[(0,67,.5),(.5,69,.5),(1,72,.5),(1.5,69,.5),(2,67,1.5)]]
    hookB=[[(0,74,.5),(.5,70,.5),(1,74,.5),(1.5,75,.5),(2,74,1),(3,72,.5),(3.5,70,.5)],[(0,69,1),(1,65,.5),(1.5,67,.5),(2,69,1.5)],[(0,70,.5),(.5,69,.5),(1,70,.5),(1.5,74,.5),(2,72,1),(3,70,.5),(3.5,69,.5)],[(0,69,.5),(.5,70,.5),(1,73,.75),(1.75,70,.25),(2,69,1.5),(3.5,67,.5)]]
    # section: bars, chords, hook, drums, who sings
    form=[(4,VA,None,0,''),(8,VA,hookA,1,'oud'),(8,VA,hookA,2,'both'),(8,VB,hookB,2,'oud'),(4,VA,None,0,'keys'),(8,VA,hookA,2,'both'),(8,VB,hookB,2,'both')]
    bar=0; K,CL=kick(),clap()
    for si,(n,ch,hook,dr,who) in enumerate(form):
        for i in range(n):
            t0=bar*4*B; notes,root=ch[i%4]; last=i==n-1; at=lambda q:t0+(q+(.10*.25 if round(q*4)%2 else 0))*B  # a light swing
            for j,m in enumerate(notes): # warm chords that breathe with the kick
                for s in(-1,1): put(fade(saw(m,4*B+.25,900 if dr else 620,0,s*7),.12,.25),t0,.034,s*.6,'duck',.35)
            for q in((0,1.5,2.75) if dr else(0,2)):
                for j,m in enumerate(notes): put(keys(m+12*(j<2),.9),at(q)+j*.004,.075,-.25+j*.16,'duck',.3,.12)
            arp=[0,2,1,3,2,1,3,2]; 
            if dr==2 or who=='keys':
                for q in range(16):
                    if q%8!=7: put(saw(notes[arp[q%8]]+12,.3,2600,2.2)*np.exp(-T(.3)*11),at(q/4),.07,.55*np.sin(q*.8),'duck',.25,.2)
            if si or i>1:
                for q,o,d in((0,0,.7),(.75,0,.4),(1.5,0,.7),(2.5,12,.4),(3,0,.6),(3.5,7,.4)) if dr else((0,0,3.5),): put(fade(np.sin(PI2*hz(root+o)*T(d*B))+.42*saw(root+o,d*B,420,.6),.006,.04),at(q),.115,0,'duck',0)
            if dr:
                for q in range(4): put(K,t0+q*B,.40,0,'drum',.02)
                for q in(1,3): put(CL,t0+q*B,.2,.05,'drum',.22)
                for q in range(16): put(noise(.12 if q%4==2 else .05,7000,14000,26 if q%4==2 else 75),at(q/4),(.11 if q%4==2 else .05)*(1 if dr>1 else .6),.3,'drum',.05)
                for q,f,g in((.75,310,.1),(1.75,390,.08),(2.25,310,.07),(2.75,390,.1),(3.25,310,.06),(3.5,390,.09)): put(drumhead(f,24,.5),at(q),g*(1 if dr>1 else .7),-.4,'drum',.2)
                if last:
                    for q in range(6): put(drumhead(250+30*q,20,.6),t0+(2.5+q*.25)*B,.06+.018*q,-.5+q*.2,'drum',.3)
            elif i>=2 or si:
                for q in range(8): put(noise(.05,7000,14000,60),at(q/2),.035*(i+1)/n,.3,'drum',.15)
            if not dr and last: t=T(4*B); put(sosfilt(butter(2,[900,9000],'band',fs=SR,output='sos'),rng.normal(size=len(t)))*(t/t[-1])**2.5,t0,.055,0,'drum',.3)
            if hook:
                for q,m,d in hook[i%4]:
                    if i==n-1 and si==len(form)-1 and q>=2: continue
                    if who in('oud','both'): put(string(m-(12 if who=='both' else 0),min(1.9,d*B+.8),.55),at(q),.3 if who=='oud' else .2,.18,'lead',.3,.22)
                    if who=='both': put(lead(m,d*B),at(q),.15,-.08,'lead',.35,.25)
            if who=='keys' or not si:
                for q,m in((0,notes[3]+12),(1.5,notes[2]+12),(3,notes[1]+12)): put(string(m,1.8,.4),at(q),.18,.25,'lead',.45,.35)
            bar+=1
    t=np.arange(N+tail)/SR; bus['duck']*=1-.55*np.exp(-(t%B)/.11)*np.interp(t,[0,4*4*B-.01,4*4*B,28*4*B-.01,28*4*B,32*4*B-.01,32*4*B],[0,0,1,1,0,0,1])
    d=int(.75*B*SR)
    for k in range(1,5): send[k%2,d*k:]+=echo.mean(0)[:-d*k]*.5**k*.9; bus['lead'][k%2,d*k:]+=echo.mean(0)[:-d*k]*.5**k*1.1
    n=int(1.5*SR); e=np.exp(-np.arange(n)/SR*4.2); mix=sum(bus.values())
    for c in(0,1): ir=lfilter([.35],[1,-.65],rng.normal(size=n)*e); mix[c]+=fftconvolve(sosfilt(butter(2,220,'high',fs=SR,output='sos'),send[c]),ir)[:N+tail]/np.sqrt(np.sum(ir**2))*.5
    mix[:,:tail]+=mix[:,N:]; o=mix[:,:N].T  # what still rings at the end comes back at the start: no seam
    o=sosfilt(butter(2,28,'high',fs=SR,output='sos'),o,axis=0); return np.tanh(o/np.percentile(np.abs(o),99.9)*1.25)*.84

# ---------- the air of the city: noise shaped by frequency repeats without a seam ----------
def hiss(n,shape):
    f=np.fft.rfftfreq(n,1/SR); return np.stack([(lambda y:y/np.std(y))(np.fft.irfft(shape(np.maximum(f,1))*np.exp(1j*rng.uniform(0,PI2,len(f))),n)) for _ in(0,1)],1)
slow=lambda n,k:sum(np.sin(PI2*(j*np.arange(n)/n)+rng.uniform(0,PI2))/j**.5 for j in range(1,k))/k**.5
def wind():
    n=SR*30; y=hiss(n,lambda f:f**-.9*(f>60)/(1+(f/900)**2)); w=hiss(n,lambda f:np.exp(-((np.log2(f/620))/.35)**2)); g=slow(n,9); return (y*(.8+.35*g)[:,None]+w*.35*np.clip(g,0,2)[:,None])*.095
def birds():
    n=SR*36; o=hiss(n,lambda f:f**-1.0*(f>50)/(1+(f/500)**2))*.022*(1+.25*slow(n,6))[:,None]
    def note(t0,f0,f1,d,g,pan,wob=0):
        t=np.arange(int(d*SR))/SR; u=t/d; ph=PI2*np.cumsum(f0+(f1-f0)*u+wob*np.sin(PI2*28*t))/SR; y=(np.sin(ph)+.12*np.sin(2*ph))*np.sin(np.pi*u)**.8*g; ix=(int(t0*SR)+np.arange(len(t)))%n
        for c,a in((0,1-pan),(1,1+pan)):
            for dl,k in((0,1),(.061,.22),(.113,.13)): o[(ix+int(dl*SR))%n,c]+=y*a*k
    for _ in range(11): # the bulbul of the gardens: a round phrase of a few notes
        t=rng.uniform(0,36); p=rng.uniform(-.8,.8); g=rng.uniform(.03,.1); b=rng.uniform(1750,2250)
        for r in rng.choice([1,1.22,1.42,.9,1.3],rng.integers(3,6)): d=rng.uniform(.09,.17); note(t,b*r*1.08,b*r*.94,d,g,p); t+=d+rng.uniform(.03,.07)
    for _ in range(26): # sparrows
        t=rng.uniform(0,36); p=rng.uniform(-.9,.9); g=rng.uniform(.012,.045); b=rng.uniform(3300,4600)
        for r in range(rng.integers(1,6)): note(t,b*1.12,b*.86,rng.uniform(.05,.08),g,p,260); t+=rng.uniform(.14,.3)
    return o*2.6
if __name__=='__main__':
    for k in sys.argv[1:] or['music','birds','wind']: save(k+'.mp3',globals()[k](),'112k' if k=='music' else '64k')
