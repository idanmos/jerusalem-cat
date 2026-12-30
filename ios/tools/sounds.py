# sounds.py <app sound folder> : the cat's own sounds, made from numbers (no recordings). Birds, wind and the song are the web game's own (s/)
import os, shutil, sys, wave
import numpy as np
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
R = 44100; rng = np.random.default_rng(7)
time = lambda s: np.arange(int(R * s)) / R
def band(x, lo, hi):                                    # keeps what is between two pitches, with soft shoulders
    f = np.fft.rfftfreq(len(x), 1 / R); f[0] = 1e-3
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt((1 + (lo / f) ** 6) * (1 + (f / hi) ** 6)), len(x))
noise = lambda t: rng.standard_normal(len(t))
def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    with wave.open(f'{out}/{name}.wav', 'wb') as w:
        w.setparams((1, 2, R, 0, 'NONE', '')); w.writeframes((x * 32767).astype('<i2').tobytes())
hit = lambda t, up, down: (1 - np.exp(-t / up)) * np.exp(-t / down)

# a soft pad on stone: a dull tap and a little sand under it
for i, pitch in enumerate([150, 172, 134], 1):
    t = time(.14)
    save(f'step{i}', band(noise(t), 60, pitch * 3) * hit(t, .002, .016) + .22 * band(noise(t), 1400, 5200) * hit(np.maximum(t - .006, 0), .003, .013), .5)
t = time(.3)
save('land', np.sin(2 * np.pi * (92 * t - 90 * t * t)) * hit(t, .002, .045) + 1.2 * band(noise(t), 80, 600) * hit(t, .001, .03) + .2 * band(noise(t), 1500, 5000) * hit(t, .004, .05), .8)
# four claws that catch the stone one after the other
t = time(.34); x = np.zeros(len(t))
for at in [0, .045, .1, .15]:
    s = np.maximum(t - at, 0); x += (t > at) * band(noise(t), 2300, 7800) * hit(s, .001, .022) * (1 + .7 * np.sin(2 * np.pi * 170 * s))
save('claws', x, .6)

# a meow: a voice whose pitch rises and falls while the mouth opens from "m" through "ya" to "ow"
def voice(length, pitch, mouth, breath):
    t = time(length); k = t / length
    f = np.interp(k, *zip(*pitch)) * (1 + .008 * np.sin(2 * np.pi * 6.5 * t) + .004 * band(noise(t), 1, 18) / .02)
    turn = 2 * np.pi * np.cumsum(f) / R; x = np.zeros(len(t))
    formants = [(np.interp(k, *zip(*track)), width, gain) for track, width, gain in mouth]
    for n in range(1, 22):
        p = f * n; g = sum(a / (1 + ((p - c) / w) ** 2) for c, w, a in formants)
        x += np.sin(turn * n + n * n * .7) * g / n ** .55 * (p < 15000)
    return t, k, x + breath * band(noise(t), 1800, 6000) * np.abs(x).max()
# a kitten's: short and high
t, k, x = voice(.42, [(0, 820), (.25, 1180), (.6, 1120), (1, 800)],
    [([(0, 700), (.3, 1500), (1, 900)], 330, 1), ([(0, 2500), (.3, 3500), (1, 2300)], 500, .8)], .015)
save('mew', x * np.interp(k, [0, .12, .5, 1], [0, 1, .85, 0]), .6)
t, k, x = voice(.82, [(0, 455), (.16, 640), (.42, 690), (.75, 560), (1, 400)],
    [([(0, 380), (.22, 950), (.5, 1150), (1, 520)], 210, 1), ([(0, 1500), (.2, 2500), (.5, 1900), (1, 1000)], 330, .75), ([(0, 3400), (1, 3300)], 500, .3)], .012)
save('meow', x * np.interp(k, [0, .1, .3, .7, 1], [0, .35, 1, .75, 0]), .75)

# a purr that closes on itself: 25 beats a second, stronger while the breath goes in
t = time(3); k = t / 3; x = np.zeros(len(t)); grain = time(.036)
for i in range(75):
    at = int(i / 25 * R) + int(rng.normal(0, 25)); inward = i < 38; level = .35 + .65 * abs(np.sin(2 * np.pi * i / 75))
    g = band(noise(grain), 45, 420 if inward else 260) * hit(grain, .002, .009) * np.hanning(len(grain) * 2)[len(grain):] * level * rng.uniform(.85, 1.15)
    np.add.at(x, (at + np.arange(len(g))) % len(x), g)
save('purr', x, .7)
t = time(.16); save('scratch', band(noise(t), 1500, 5200) * hit(t, .004, .045) * (1 + .6 * np.sin(2 * np.pi * 95 * t)), .6)
clay = lambda t, f=1: (np.sin(2 * np.pi * 262 * f * t) + .5 * np.sin(2 * np.pi * 771 * f * t) + .3 * np.sin(2 * np.pi * 1420 * f * t)) * hit(t, .001, .05)
t = time(.24); save('push', clay(t, .8) * .6 + band(noise(t), 300, 1500) * hit(t, .02, .07), .55)
t = time(.7); x = band(noise(t), 900, 6500) * hit(t, .001, .06)
for at, f in [(0, 1), (.05, 1.5), (.11, 1.2), (.19, 1.9), (.3, 1.6)]: s_ = np.maximum(t - at, 0); x += (t > at) * clay(s_, f) * (.7 - at)
save('crash', x, .8)
# bells: the web game's own notes and overtones (sound.js)
bell = lambda t, note: sum(a * np.sin(2 * np.pi * 523.25 * 2 ** (note / 12) * m * t) * np.exp(-t / d) for m, a, d in [(1, 1, .28), (2.76, .35, .13), (5.4, .12, .06)]) * (1 - np.exp(-t / .003))
t = time(1.2)
for i, note in enumerate([0, 2, 4, 7, 9], 1): save(f'bell{i}', bell(t, note), .5)
t = time(2.4); save('chord', sum((t > i * .13) * bell(np.maximum(t - i * .13, 0), n) for i, n in enumerate([0, 4, 9, 12, 16, 21, 24])), .6)
t = time(.5); save('cape', band(noise(t), 300, 1700) * np.sin(np.pi * t / .5) ** 2, .5)
t = time(.12); save('shoe', band(noise(t), 90, 900) * hit(t, .001, .014) + .3 * band(noise(t), 2000, 5000) * hit(t, .001, .006), .5)
# a herd that starts to run on grass: small hard hooves on soft ground, many, further and further away
t = time(2.6); x = np.zeros(len(t))
for at in np.sort(rng.beta(1.2, 1.9, 70)) * 2.45: s_ = np.maximum(t - at, 0); x += (t > at) * (band(noise(t), 70, 260) + .12 * band(noise(t), 900, 2600)) * hit(s_, .002, .02) * rng.uniform(.4, 1) * (1 - at / 3)
save('hooves', x, .55)
for name in ['birds', 'wind', 'music']: shutil.copy(os.path.join(os.path.dirname(os.path.abspath(__file__)), f'../../s/{name}.mp3'), out)
