"""Heights of the ground in a square, from the open AWS terrain tiles:  hills(cx, cz, half, n) -> n x n metres"""
import io,math,urllib.request,numpy as np
from PIL import Image
from geo import O,KX,KZ
Z=15;S=2**Z*256;tiles={}
def tile(a,b):
  if (a,b) not in tiles:
    im=np.asarray(Image.open(io.BytesIO(urllib.request.urlopen(f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{Z}/{a}/{b}.png',timeout=60).read())).convert('RGB')).astype(np.float64)
    tiles[a,b]=im[...,0]*256+im[...,1]+im[...,2]/256-32768
  return tiles[a,b]
def at(px,py): x,y=int(px),int(py);return tile(x//256,y//256)[y%256,x%256]
def height(x,z):
  lo=O[0]+x/KX;la=math.radians(O[1]-z/KZ);px=(lo+180)/360*S-.5;py=(1-math.asinh(math.tan(la))/math.pi)/2*S-.5;u=px%1;v=py%1
  return (at(px,py)*(1-u)+at(px+1,py)*u)*(1-v)+(at(px,py+1)*(1-u)+at(px+1,py+1)*u)*v
def hills(cx,cz,half,n):
  from scipy.ndimage import gaussian_filter
  h=np.array([[height(cx-half+2*half*i/(n-1),cz-half+2*half*j/(n-1)) for i in range(n)] for j in range(n)]);return gaussian_filter(h,1)
