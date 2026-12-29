import sys,glob
from PIL import Image
f=sorted(glob.glob(f'shots/{sys.argv[1]}*.png'),key=lambda s:s);im=Image.new('RGB',(1688,390*((len(f)+1)//2)))
for i,p in enumerate(f): im.paste(Image.open(p).convert('RGB').resize((844,390)),(i%2*844,i//2*390))
im.save('shots/sheet.png')
