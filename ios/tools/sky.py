# sky.py <app data folder> : the sky's photograph as light. The same reading of the picture as skySurface in Surfaces.metal, all round, with the
# ground below and without the sun itself (the app has a sun of its own). The middle of the picture = north (-z), its right side = east (+x).
import sys
import numpy as np
from PIL import Image
out = sys.argv[1]
SUN, HAZE, GROUND = (-0.573, 0.454, 0.683), np.array([0.63, 0.60, 0.56]), np.array([0.153, 0.117, 0.065])
W, H = 512, 256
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
np.dstack([c, np.ones((H, W))]).astype('<f4').tofile(out + '/Sky.floats') # red, green, blue, 1; row by row from the top
