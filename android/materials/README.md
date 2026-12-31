# The materials of a real place (plan steps 2.3 and 2.4)

One `.mat` a material, named as the pieces of a pack name it (`ashlar.near.3` is
`ashlar.mat`), ported function by function from `ios/JerusalemCat/Surfaces.metal`
with the same constant names and values. `grey.mat` is the grey place and stays;
`plain.mat` is both the plain boxes (`boxes = 1`, set by `Picture`, shading
unchanged) and the real plain surface (`boxes = 0`, the default).

Shared code is included, not copied: `finish.glsl` (the baked light: tint squared,
`color.a` the sky a point sees, `uv1.x` the warm bounce, the haze, the emission),
`lit.glsl` (`tint()`, `lit()`), `weather.glsl` and `stone.glsl`. `matc` is run
from this folder by the build so the `#include`s are found beside the material.

## What an instance wants before it is drawn

- `look`, a float4 on every material that has it: x light from the walls, y sky,
  z haze, w 0 roaming, 1 a course, 2 a course in the evening. The day on a course
  is `(1, 1, 1, 1)`, an evening `(3.4, 1, 1, 2)` with the walls at 1 (Look.swift).
  Unset, it is all zeroes: no bounce and no haze, not the day. `person` has no
  look (it finishes with float4(1.0), as in the Metal) and takes `pose` per
  person; `glow` takes `glowColor` per ball; `shade` and `city` take neither.
- Its pictures, bound by sampler name. The name is the picture's name in
  `ios/Data` (`block`, `block_n`, `clouds`, ...), except `sheet`, which is the
  place's own sheet (`Places/N.jpg` on course N, `city.jpg` for the city), and
  `ground_map`, which is the place's map (`ground_map.png` on course 1 and
  in roaming, `Places/Nmap.png` on the other real courses). Picture.dress
  rebinds both when the place changes and lets the last place's go. Each `.mat` says at its
  head which pictures it wants. Do not draw a material whose pictures are not
  bound yet: fall back to `grey` for that piece.
- A real `plain` piece wants its own instance with `boxes` left at 0, not the
  boxes' instance.

## How the pictures are read

As `World.picture` reads them on the iPhone, so the shader sums are the same:

| Pictures | Colour space | Sampler |
|---|---|---|
| `block`, `ashlar`, `roof`, `plaster`, `rtile`, `wood`, `dirt`, `props`, `leaves`, `feathers`, `pave`, `asph`, `sheet` | sRGB | repeat (clamped for `sheet`), linear, mipmaps, anisotropy 8 (none for `sheet`) |
| `block_n`, `roof_n`, `plaster_n`, `rtile_n`, `wood_n`, `dirt_n`, `pave_n` | raw | repeat, linear, mipmaps, anisotropy 8 |
| `clouds` | raw | repeat, linear, mipmaps, no anisotropy (the Metal's `soft`) |
| `ground_light`, `ground_map`, `sky0` | raw | clamped, linear, mipmaps |

Every material sets `flipUV : false`: uv is read as baked, and `v = 0` is the
top row of the picture, as in the Metal. Whoever uploads a picture flips its
rows (or sets the equivalent in the upload) so that holds; a sign reading
backwards or a ground map mirrored north to south is this, wrong. The normal
pictures' green channel is read the same way as on the iPhone under that rule.

## Not here yet

`fur`, `gazelle` and `beast` from `World.makeMaterials` are not ported: they
belong with the cat and the living things (plan step 3), not with a place.
The sky's light as a cube map from `Sky.floats` is plan 2.3's other half;
`sky.mat` is only the sky that is seen.
