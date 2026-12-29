cd /home/user; export PYTHONPATH=/home/user/bv/lib/python3.13/site-packages
for p in "$@"; do python3.13 lion/lion.py ${p//+/ } 2>&1 | grep -v "Fra:\|Saved\|^Info\|^$" | tail -4; done
python3 -c "
import sys
from PIL import Image
N=[a.split('+')[0]+('w' if 'wings' in a else '') for a in sys.argv[1:]]
W=Image.new('RGB',(1380,520*len(N)))
for j,n in enumerate(N):
  for i in range(3):W.paste(Image.open(f'/tmp/lh/{n}{i}.png').convert('RGB'),(i*460,j*520))
W.save('shots/my.png')" "$@"
