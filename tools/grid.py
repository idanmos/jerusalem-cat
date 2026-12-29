import sys,glob
from PIL import Image,ImageDraw
f=sorted(glob.glob(f'shots/{sys.argv[1]}*.png'));w,h=440,784;n=4
im=Image.new('RGB',(w*n,h*((len(f)+n-1)//n)));d=ImageDraw.Draw(im)
for i,p in enumerate(f): im.paste(Image.open(p).convert('RGB').resize((w,h)),(i%n*w,i//n*h));d.text((i%n*w+6,i//n*h+h-14),p.split('/')[-1],fill='red')
im.save(f'shots/grid-{sys.argv[1]}.png')
