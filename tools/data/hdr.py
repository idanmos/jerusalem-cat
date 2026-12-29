import numpy as np
def load(p):
  f=open(p,'rb').read();i=f.index(b'\n\n')+2;j=f.index(b'\n',i);_,h,_,w=f[i:j].split();h=int(h);w=int(w);d=np.frombuffer(f,np.uint8,offset=j+1);k=0;out=np.zeros((h,w,4),np.uint8)
  for y in range(h):
    k+=4
    for c in range(4):
      x=0
      while x<w:
        n=int(d[k]);k+=1
        if n>128: out[y,x:x+n-128,c]=d[k];k+=1;x+=n-128
        else: out[y,x:x+n,c]=d[k:k+n];k+=n;x+=n
  e=out[...,3:].astype(np.float32);return out[...,:3]*np.exp2(e-136)
