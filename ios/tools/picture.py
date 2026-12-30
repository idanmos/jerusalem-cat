# picture.py <work folder> <out.jpg> <width> <height> [part of the width that the cat takes] : the cat with its cape over the roofs of the Old City,
# in any size: for the README, for a store's header, for a poster. Drawn by the previewer from the app's own models, so it is a render and not a screenshot.
#   RAYS=3 for a quick look
import os, subprocess, sys
from PIL import Image
here = os.path.dirname(os.path.abspath(__file__)); work, out, W, H = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]); part = float(sys.argv[5]) if len(sys.argv) > 5 else .36 if W > H * 1.8 else .5 if W > H else .8
CITY = '1723.9676 5.875 1003.8319 1723.1943 {up} 980.8449'           # from a roof of course 7: where the camera stands, and where it looks
FIELD = 44 if W > H else 62
if not os.path.exists(work + '/preview'): subprocess.check_call(['sh', here + '/linux/preview.sh', work, '7'])
def draw(name, pose, w, h, field, **env):
    open(f'{work}/{name}.pose', 'w').write(pose)
    subprocess.check_call([work + '/preview', work + '/data', work + '/raw', f'{work}/{name}.pose', f'{work}/{name}.ppm', str(w), str(h), os.environ.get('RAYS', '8'), str(field)], env={**os.environ, 'PLACE': '7', **env})
    return Image.open(f'{work}/{name}.ppm').convert('RGB')
def cut(name, picture): return Image.merge('RGBA', (*picture.split(), Image.open(f'{work}/{name}.ppm.a').convert('L')))
look = CITY.format(up=5.0)
sky = draw('sky', look + '\nthing pom 1724.27 -9 1012.83 0 0 1\n', W, H, FIELD, ALONE='1')      # something behind the camera, so that there is only sky
city = cut('city', draw('city', look, W, H, FIELD, LAYER='1'))
k = W * part / 973; cat = cut('cat', draw('cat', open(here + '/pictures/flying_cat.pose').read(), int(1650 * k), int(1500 * k), 40, ALONE='1', LAYER='1')); cat = cat.crop(cat.getbbox())
whole = Image.alpha_composite(sky.convert('RGBA'), city); whole.alpha_composite(cat, (int((W - cat.width) * .5), max(0, int(H * .36 - cat.height * .42))))
whole.convert('RGB').save(out, quality=86, optimize=True, progressive=True); print(out, W, H, os.path.getsize(out) // 1000, 'KB')
