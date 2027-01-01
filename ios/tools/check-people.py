"""Holds the eight people, as they dress in summer and in winter, to the game's limbs and to each other.

    python3 ios/tools/check-people.py            (needs numpy)

One file holds the eight people: what the whole year shows of each is there once, beside it the clothes of either half.
The eyes are where PeopleBodies.swift closes the lids, and everybody stands on the ground.
In winter no leg, foot or arm is bare. The walk, the wave and a turned head pull no cloth into a thread, in summer or winter; nobody has an opening of a hand's size
to look through; it costs no more triangles than summer. The old man's cap is cloth that falls over its band, not a helmet, and no hair comes through the kippa.
It cannot see whether a coat looks right, nor how it hangs between these poses: that takes pictures, in both lights.
"""
import datetime, os, re, struct, sys, zlib
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)); APP = HERE + '/../JerusalemCat/'; bad = []
DOT = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('t', 'i1', 4), ('b', 'i1', 4), ('uv', '<f4', 2), ('c', 'u1', 4), ('e', '<f4', 2)])
SKIN, CLOTH, HAIR, EYE, KNIT, HEAD = 0, 1, 2, 4, 5, 1
def check(name, good, said=''): print('PASS' if good else 'FAIL', name, said, flush=True); good or bad.append(name)
def read(file):                                            # a pack -> name: points, triangles
    raw = zlib.decompress(open(f'{HERE}/../Data/Places/{file}.things', 'rb').read(), -15); n = struct.unpack_from('<I', raw, 4)[0]; heads = [struct.unpack_from('<24s4I6f', raw, 8 + 64 * i) for i in range(n)]; at = 8 + 64 * n
    dots = np.frombuffer(raw, DOT, sum(h[2] for h in heads), at); index = np.frombuffer(raw, '<u4', sum(h[4] for h in heads), at + dots.nbytes)
    return {h[0].split(b'\0')[0].decode(): (dots[h[1]:h[1] + h[2]], index[h[3]:h[3] + h[4]].reshape(-1, 3)) for h in heads}
def turn(v, a, i, j): c, s = np.cos(a), np.sin(a); o = v.copy(); o[:, i], o[:, j] = v[:, i] * c - v[:, j] * s, v[:, j] * c + v[:, i] * s; return o
def limb(v, size, l, ph, st, wave, head):                  # limb() of Surfaces.metal, without the breath and the bob, which move all alike
    if l == 1: o = np.array([0, 1.5, .02]) * size; v = turn(v - o, head, 2, 0) + o
    elif 2 <= l <= 5:
        side = 1 if l > 3 else -1; k = wave if l > 3 else 0; sh, el = (np.array([side * x, y, .012]) * size for x, y in ((.145, 1.37), (.196, 1.125)))
        if l % 2: v = turn(v - el, (.12 + st * (.22 + .16 * max(0, -side * np.sin(ph)))) * (1 - k) + .35 * k, 1, 2); v = (turn(v, .45 * wave, 0, 1) if l > 3 else v) + el
        v = turn(v - sh, -side * np.sin(ph) * .42 * st * (1 - k) + 2.75 * k, 1, 2) + sh
    elif l > 5:
        a = ph + (0 if l < 8 else np.pi); hip, knee = np.array([0, .9, 0]) * size, np.array([0, .5, .004]) * size
        if l % 2: v = turn(v - knee, -(.06 + .85 * max(0, np.cos(a))) * st, 1, 2) + knee
        v = turn(v - hip, np.sin(a) * .42 * st, 1, 2) + hip
    if l < 6: hip = np.array([0, .9, 0]) * size; v = turn(turn(v, np.sin(ph) * .07 * st, 2, 0) - hip, np.sin(ph) * .045 * st, 0, 1) + hip + [size * .02 * np.sin(ph) * st, 0, 0]
    return v
def bones(d): t = d['e'][:, 1].astype(float) + .5; size = .72 if t[0] > 65536 else 1.; t %= 65536; return size, (t % 32).astype(int), (t % 1024 // 32).astype(int), np.floor(t / 1024)[:, None] / 63
def posed(d, *pose):
    size, a, b, k = bones(d); p = d['p'].astype(float); q = np.stack([limb(p.copy(), size, l, *pose) for l in range(10)]); i = np.arange(len(p)); return q[a, i] * (1 - k) + q[b, i] * k
POSES = {'stride %d' % (45 * k): (k * np.pi / 4, 1, 0, 0) for k in range(8)} | {'wave': (.4, 0, 1, 0), 'head left': (.4, 0, 0, 1), 'head right': (.4, 0, 0, -1)}
def pulled(d, f):                                          # the most that a pose lengthens an edge: metres, and which pose
    side = lambda p: np.linalg.norm(p[f] - p[np.roll(f, 1, 1)], axis=2); rest = side(d['p'].astype(float)); return max(((side(posed(d, *v)) - rest).max(), k) for k, v in POSES.items())
def through(p, f, eye=(3, .35), cell=.005):                # cm2 in the picture of a cat 3 m away where the nearest face looks away from it: those are not drawn. Of 12 places around: the worst, and where
    t = p[f]; n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); size = np.linalg.norm(t - np.roll(t, 1, 1), axis=2).max(1); S, N = [], []
    for k in range(1, 40):
        m = np.ceil(size / .003).clip(1, 39) == k
        if m.any(): u = np.array([(i + 1 / 3, j + 1 / 3) for i in range(k) for j in range(k - i)]) / k; w = np.c_[1 - u.sum(1), u]; S.append(np.einsum('ij,tjk->tik', w, t[m]).reshape(-1, 3)); N.append(np.repeat(n[m], len(w), 0))
    S, N = np.concatenate(S), np.concatenate(N); worst = (0, 0)
    for yaw in range(0, 360, 30):
        a = np.radians(yaw); q = S - [np.sin(a) * eye[0], eye[1], np.cos(a) * eye[0]]; flat = np.hypot(q[:, 0], q[:, 2]); x = (np.arctan2(q[:, 2] * np.sin(a) - q[:, 0] * np.cos(a), -q[:, 0] * np.sin(a) - q[:, 2] * np.cos(a)) * eye[0] / cell).round().astype(int); y = (q[:, 1] / flat * eye[0] / cell).round().astype(int)
        x -= x.min(); y -= y.min(); at = x * (y.max() + 1) + y; away = np.linalg.norm(q, axis=1); face = (N * q).sum(1) < 0; near = []
        for m in (face, ~face): b = np.full(at.max() + 1, 99.); np.minimum.at(b, at[m], away[m]); near.append(b)
        worst = max(worst, (int((near[1] < near[0] - .012).sum()) * cell * cell * 1e4, yaw))
    return worst

if __name__ == '__main__':
    pack = read('people'); whole = lambda s, i: (np.concatenate([pack[f'person.{k}{i}'][0] for k in ('body', s)]), np.concatenate([pack[f'person.body{i}'][1], pack[f'person.{s}{i}'][1] + len(pack[f'person.body{i}'][0])]))
    summer, winter = ({f'person.body{i}': whole(s, i) for i in range(8)} | {f'person.far{i}': pack[f'person.{s}far{i}'] for i in range(8)} for s in ('summer', 'winter')); swift = open(APP + 'Rendering/PeopleBodies.swift').read(); shader = re.search(r'float3 limb\(.*?\n\}', open(APP + 'Surfaces.metal').read(), re.S)[0]
    check("the limbs here are the shader's", all(k in shader for k in ('0.145, 1.37, 0.012', '0.196, 1.125, 0.012', '* 0.42 * st', '2.75, k', '0.12 + st * (0.22 + 0.16 *', '0.0, 0.9, 0.0', '0.0, 0.5, 0.004', '0.06 + 0.85 *', '* 0.07 * st', '* 0.045 * st')))
    first, last = map(int, re.search(r'day >= (\d+) \|\| day <= (\d+)', swift).groups()); days = {(11, 14): 0, (11, 15): 1, (12, 31): 1, (1, 1): 1, (3, 15): 1, (3, 16): 0, (7, 1): 0}
    check('coats from November 15 to March 15', all((n >= first or n <= last) == bool(v) for (m, d), v in days.items() for n in [datetime.date(2026, m, d).timetuple().tm_yday]))
    check('the pieces that PeopleBodies.swift asks for', set(pack) == {f'person.{k}{i}' for k in ('body', 'summer', 'winter', 'summerfar', 'winterfar') for i in range(8)} and '[["body", worn], [worn + "far"]]' in swift and '"winter" : "summer"' in swift)
    size = os.path.getsize(f'{HERE}/../Data/Places/people.things'); check('the clothes of winter are no second file', size < 8e6, f'{size} bytes')
    for k in ('body', 'far'): n = [sum(len(f) for name, (d, f) in p.items() if k in name) for p in (summer, winter)]; check(f'{k}: no more triangles in winter', n[1] <= n[0], f'{n[1]} and in summer {n[0]}')
    lids = [tuple(map(float, x)) for x in re.findall(r'\(0\.0305, ([\d.]+), (-[\d.]+), \(', swift)]
    for i in range(8):
        (s, sf), (w, wf) = summer[f'person.body{i}'], winter[f'person.body{i}']; eye = [d['p'][d['e'][:, 0].round() == EYE].mean(0) for d in (s, w)]; size, a, b, k = bones(w); y = w['p'][:, 1] / size
        check(f'{i} the same eyes, under the lids', np.abs(eye[0] - eye[1]).max() < 5e-4 and abs(eye[1][1] - lids[i][0]) < .011 and abs(eye[1][2] - lids[i][1]) < .013)
        check(f'{i} stands on the ground', abs(w['p'][:, 1].min()) < .002)
        bare = (w['e'][:, 0].round() == SKIN) & (a != HEAD) & (b != HEAD) & ~((a == 0) & (y > 1.34)) & ~(np.isin(a, (3, 5)) & (y < .95)); check(f'{i} nothing bare but face and hands', not bare[wf].all(1).any(), f'{bare[wf].all(1).sum()} triangles')
        m, warm = pulled(w, wf), pulled(s, sf); check(f'{i} no cloth pulled into a thread', max(m[0], warm[0]) < .20, '%.0f cm in the %s; in summer %.0f cm in the %s' % (m[0] * 100, m[1], warm[0] * 100, warm[1]))
        rest, go = through(w['p'].astype(float), wf), through(posed(w, np.pi / 2, 1, 0, 0), wf); check(f'{i} is not looked through', rest[0] < 30 and go[0] < 60, 'standing %.0f cm2, striding %.0f' % (rest[0], go[0]))
    for name, pack in (('summer', summer), ('winter', winter)):   # a helmet is widest at its rim
        d = pack['person.body3'][0]; e = d['p'][d['e'][:, 0].round() == EYE].mean(0); q = d['p'][(d['e'][:, 0].round() == CLOTH) & (d['e'][:, 1] % 32 == HEAD)] - [0, e[1], e[2] + .095]; back = q[q[:, 2] > .02]; r = np.hypot(back[:, 0], back[:, 2]); h = back[r > r.max() - .002, 1].mean() - back[:, 1].min(); check(f'the flat cap in {name} falls over its band', h > .012, '%.0f mm over its edge' % (h * 1000))
        d = pack['person.body1'][0]; k = d['e'][:, 0].round(); e = d['p'][k == EYE].mean(0); hair, kippa = d['p'][k == HAIR].astype(float), d[k == KNIT]; hair = hair[np.linalg.norm((hair - [0, e[1] + .115, e[2] + .125]) * [1, .9, 1], axis=1) < .06]
        i = np.linalg.norm(hair[:, None] - kippa['p'][None], axis=2).argmin(1); out = ((hair - kippa['p'][i]) * kippa['n'][i, :3] / 127).sum(1).max(); check(f'no hair through the kippa in {name}', out < .001, '%.0f mm' % (out * 1000))
    print(len(bad), 'failed'); sys.exit(bool(bad))
