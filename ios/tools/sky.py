# sky.py <app data folder> : the sky's photograph as light. The same reading of the picture as skySurface in Surfaces.metal, all round, with the
# ground below and without the sun itself (the app has a sun of its own). Middle of the picture = north (-z), its right side = east (+x).
import subprocess, sys
import numpy as np
from PIL import Image
out = sys.argv[1]
SUN, HAZE, GROUND = (-0.573, 0.454, 0.683), np.array([0.63, 0.60, 0.56]), np.array([0.153, 0.117, 0.065])
W, H = 1024, 512
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
photo = Image.open(out + '/sky0.jpg').convert('RGB').resize((W, 266), Image.BOX)
photo = np.asarray(photo, np.float32) / 255
turn, up = np.meshgrid(((np.arange(W) + .5) / W - .5) * 2 * np.pi, 90 - (np.arange(H) + .5) / H * 180)
u = (0.5968 + (turn - np.arctan2(SUN[0], -SUN[2])) / (2 * np.pi)) % 1
v = np.clip((90 - np.maximum(up, -2)) / 93.516, 0, 1)
c = photo[np.minimum((v * 266).astype(int), 265), (u * W).astype(int) % W] ** 2.2
c = np.minimum(c / np.maximum(1 - c, .03), 14) * 1.5
c += (HAZE - c) * (smooth(5, .4, up) * .75)[..., None]
c = np.minimum(c, 6)                                    # the sun shines by itself, not from here
c += (GROUND - c) * smooth(0, -4, up)[..., None]
planes = c[..., [1, 2, 0]].astype('<f4').transpose(2, 0, 1).tobytes()
subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'gbrpf32le', '-s', f'{W}x{H}', '-i', '-', '-compression', 'zip16', '-format', 'half', '-frames:v', '1', out + '/Sky.exr'], input=planes, check=True)
