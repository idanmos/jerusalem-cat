"""Diagnostic projection of packed meshes, independent scale per cell. No device lighting."""
from pathlib import Path
import struct
import zlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parents[2]
raw = zlib.decompress((root / 'ios/Data/Places/loose.things').read_bytes(), -15)
count = struct.unpack_from('<I', raw, 4)[0]
heads = [struct.unpack_from('<24s4I6f', raw, 8 + 64*i) for i in range(count)]
offset = 8 + 64*count
indices = offset + 44*sum(h[2] for h in heads)
names = list(dict.fromkeys(h[0].rstrip(bytes(1)).decode().split('.')[-1] for h in heads))       # a thing is one piece for each of its materials
canvas = Image.new('RGB', (1920, 440*((len(names)+3)//4)), '#eee8de')
draw = ImageDraw.Draw(canvas)
try:
    font = ImageFont.truetype('DejaVuSans.ttf', 26)
except OSError:
    font = ImageFont.load_default()
for j, name in enumerate(names):
    x0, y0 = 240+480*(j%4), 200+440*(j//4)
    draw.rounded_rectangle((x0-227,y0-187,x0+227,y0+222), 20, fill='#f9f6f0')
    points, colors, faces, known = [], [], [], 0
    for _, first, size, begin, length, *_ in (h for h in heads if h[0].rstrip(bytes(1)).decode().split('.')[-1] == name):
        points.append(np.ndarray((size,3),'<f4',raw,offset+44*first,strides=(44,4)))
        colors.append(np.ndarray((size,3),'u1',raw,offset+44*first+32,strides=(44,1)))
        faces.append(np.frombuffer(raw,'<u4',length,indices+4*begin).reshape(-1,3)+known); known += size
    points, colors, faces = map(np.concatenate, (points, colors, faces))
    projected = points @ np.array([[.866,-.2,.458],[0,.916,.4],[-.5,-.346,.793]])
    projected -= (projected.min(0)+projected.max(0))*.5
    projected *= 316/np.ptp(projected[:,:2],0).max()
    vertices = projected[faces]
    normals = np.cross(vertices[:,1]-vertices[:,0], vertices[:,2]-vertices[:,0])
    normals /= np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
    light = np.clip(.63+.47*(normals@[-.5,.7,.51]),.42,1.1)
    # Z buffer avoids painter-order errors around handles and thin slats.
    depth = np.full((400,400),-np.inf)
    tile = np.full((400,400,3),[249,246,240],dtype=np.uint8)
    for i in np.flatnonzero(normals[:,2]>0):
        tri = vertices[i]*[1,-1,1]+[200,185,0]
        a,b,c = tri
        x,y = np.floor(np.min(tri[:,:2],axis=0)).astype(int)
        u,v = np.ceil(np.max(tri[:,:2],axis=0)).astype(int)+1
        yy,xx = np.ogrid[y:v,x:u]
        d,e = b-a,c-a
        det = d[0]*e[1]-d[1]*e[0]
        if abs(det)<1e-9: continue
        r = ((xx-a[0])*e[1]-(yy-a[1])*e[0])/det
        s = ((yy-a[1])*d[0]-(xx-a[0])*d[1])/det
        z = a[2]+r*d[2]+s*e[2]
        inside = (r>=0)&(s>=0)&(r+s<=1)&(z>depth[y:v,x:u])
        depth[y:v,x:u][inside] = z[inside]
        tile[y:v,x:u][inside] = np.minimum(255,colors[faces[i,0]]*light[i])
    canvas.paste(Image.fromarray(tile),(x0-200,y0-180))
    label = name.replace('-',' ').title()
    draw.text((x0,y0+185),label,font=font,fill='#162036',anchor='mm')
out = root/'docs/roaming-props.png'
out.parent.mkdir(exist_ok=True)
canvas.resize((960,canvas.height//2),Image.Resampling.LANCZOS).save(out)
