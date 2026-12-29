# how long every picture stayed on the screen: identical frames in a 60 fps recording are missed frames
import subprocess,sys,numpy as np
W,H=74,160
p=subprocess.Popen(['ffmpeg','-v','error','-i',sys.argv[1],'-vf',f'scale={W}:{H}:flags=area,format=gray','-fps_mode','cfr','-r','60','-f','rawvideo','-'],stdout=subprocess.PIPE)
a=np.frombuffer(p.stdout.read(),np.uint8).reshape(-1,H,W).astype(int);d=np.abs(np.diff(a,axis=0)).mean((1,2));print(len(a),'pct',np.percentile(d,[1,5,10,25,50,75,95]).round(3))
new=d>.12
for s in range(0,len(d)//60,3):
  n=new[s*60:(s+3)*60];run=mx=0
  for v in n:
    run=0 if v else run+1;mx=max(mx,run)
  print(s,'fps',round(n.sum()/3),'longest hold ms',round((mx+1)*16.7),'move',d[s*60:(s+3)*60].mean().round(2))
