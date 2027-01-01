# mend.py <app data folder> [--check] : repairs of Places/roaming.mesh, for what the exporter leaves open, flat or hanging.
# Every fault is found by its shape, so a mended mesh goes through again and stays as it is, to the byte.
# --check changes nothing and fails if a fault is left. Its last test knows nothing of the repairs: it looks from where the camera of a cat can be,
# and counts what is seen from a side that is not drawn. What it cannot tell is whether a thing looks right; that takes an eye.
import base64, json, os, re, subprocess, sys, tempfile, zlib
import numpy as np

here = os.path.dirname(os.path.abspath(__file__))
POINT = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('t', 'i1', 4), ('b', 'i1', 4), ('uv', '<f4', 2), ('c', 'u1', 4), ('e', '<f4', 2)])  # bake.cpp, Out
HEAD = np.dtype([('name', 'S24'), ('v0', '<u4'), ('vc', '<u4'), ('i0', '<u4'), ('ic', '<u4'), ('lo', '<f4', 3), ('hi', '<f4', 3)])
KINDS = {k: (float(a), f == '1') for k, a, f in re.findall(r'\{"(\w+)", ([\d.]+)f?, (\d)\}', open(here + '/bake.cpp').read())}  # mean colour, v runs up
BARE = ('plain', 'metal', 'glass', 'hill', 'water', 'grass')  # no picture
SMOOTH = BARE + ('prop', 'leaf', 'cloth', 'sign')             # no bumps
UNLIT = ('facade', 'hill', 'leaf', 'ground')                  # their light is not in their points, or has rules of its own
BOTH = ('leaf', 'cloth', 'grass')                             # drawn from both sides
REACH = 46                                                    # how far the cat may go from the middle
EYES = 62, -8, 45                                             # and no eye ever leaves this: how far from the middle, how low, how high

# light: that of bake.cpp for some points, how much sky each sees and what the sunlit walls around give back.
# see: for some eyes, the faces met from behind with nothing drawn right after them
# hidden: for some faces, whether open air ever reaches the side that is drawn. No sky from there, nor from what is met there, twice over
TRACE = r'''
#include "trace.h"
#include <cstdio>
#include <fstream>
#include <random>
#include <thread>
using namespace std;
struct Face { V3 a, b, c, color; }; struct Ask { V3 p, n; int rays, seed; }; struct Seen { int face, eye; float far; };
template <class A> vector<A> read(const char *f) { ifstream s(f, ios::binary | ios::ate); vector<A> v((size_t)s.tellg() / sizeof(A)); s.seekg(0); s.read((char *)v.data(), v.size() * sizeof(A)); return v; }
template <class A> void write(const char *f, const vector<A> &v) { ofstream(f, ios::binary).write((const char *)v.data(), v.size() * sizeof(A)); }
template <class F> void spread(size_t n, F work) { vector<thread> th; const size_t C = max(1u, thread::hardware_concurrency()); for (size_t c = 0; c < C; c++) th.emplace_back([&, c] { for (size_t i = c; i < n; i += C) work(i); }); for (auto &t : th) t.join(); }
int main(int, char **av) {
  auto F = read<Face>(av[2]); vector<V3> normal; Tracer T; for (auto &f : F) { T.add(f.a, f.b, f.c, (int)normal.size()); normal.push_back(unit(cross(f.b - f.a, f.c - f.a))); } T.build();
  if (av[1][0] == 's') { auto Q = read<V3>(av[3]); const int RAYS = 1200; vector<vector<Seen>> of(Q.size()); spread(Q.size(), [&](size_t i) { float turn = i * .7548777f; turn -= floor(turn);
      for (int k = 0; k < RAYS; k++) { float y = 1 - 2 * (k + .5f) / RAYS, r = sqrt(1 - y * y), a = 6.28318f * (k * .618034f + turn); V3 d{r * cos(a), y, r * sin(a)}; Hit h, g;
        if (!T.walk(Q[i], d, 40, h, [&](const Hit &q) { return dot(normal[q.tri], d) > 1e-3f ? 1 : 0; })) continue;
        if (!T.walk(Q[i], d, h.t + .012f, g, [&](const Hit &q) { return dot(normal[q.tri], d) < 0 ? 2 : 0; })) of[i].push_back({h.tri, (int)i, h.t}); }
      if (of[i].size() > RAYS * .45f) of[i].clear(); }); // more than that: this eye is inside of something
    // rays may miss a small hole, so every small face also asks the eyes around it: do you see my back, with nothing drawn right after it?
    vector<vector<int>> cell(64 * 64); auto at = [](float v) { return min(63, max(0, int(v / 2 + 32))); }; for (size_t i = 0; i < Q.size(); i++) cell[at(Q[i].z) * 64 + at(Q[i].x)].push_back((int)i);
    vector<vector<Seen>> on(F.size()); spread(F.size(), [&](size_t f) { V3 m = (F[f].a + F[f].b + F[f].c) * (1 / 3.f), n = normal[f], w = cross(F[f].b - F[f].a, F[f].c - F[f].a); if (dot(w, w) > .36f || dot(w, w) < 1e-9f || m.x * m.x + m.z * m.z > 2500) return;
      vector<int> some; for (int z = at(m.z) - 2; z <= at(m.z) + 2; z++) for (int x = at(m.x) - 2; x <= at(m.x) + 2; x++) if (z >= 0 && x >= 0 && z < 64 && x < 64) for (int e : cell[z * 64 + x]) { V3 d = Q[e] - m; if (dot(d, n) < -.12f * sqrt(dot(d, d)) && dot(d, d) > .09f) some.push_back(e); }
      const float step = max(1.f, some.size() / 24.f); for (float k = 0; k < some.size(); k += step) { int e = some[(size_t)k]; V3 d = Q[e] - m; float l = sqrt(dot(d, d)); d = d * (1 / l); Hit h;
        if (T.walk(m + d * .002f, d, l, h, [&](const Hit &q) { return dot(normal[q.tri], d) > 0 ? 2 : 0; })) continue;
        if (!T.walk(m + d * .003f, d * -1.f, .015f, h, [&](const Hit &q) { return q.tri != (int)f && dot(normal[q.tri], d) > 0 ? 2 : 0; })) on[f].push_back({(int)f, e, l}); } });
    vector<Seen> all; for (auto *v : {&of, &on}) for (auto &q : *v) all.insert(all.end(), q.begin(), q.end()); write(av[4], all); return 0; }
  if (av[1][0] == 'h') { auto Q = read<int>(av[3]); vector<char> out(Q.size()); vector<V3> D; for (int k = 0; k < 96; k++) { float y = 1 - 2 * (k + .5f) / 96, r = sqrt(1 - y * y), a = k * 2.399963f; D.push_back({r * cos(a), y, r * sin(a)}); }
    auto any = [](const Hit &) { return 1; }; const float UP = .15f; // a flatter ray may leave below the ground, where the map ends
    auto sky = [&](V3 p, int g, int from, int step) { for (int k = from; k < 96; k += step) { Hit h; if (D[k].y > UP && dot(D[k], normal[g]) > .02f && !T.walk(p + normal[g] * .004f, D[k], 160, h, any)) return true; } return false; };
    spread(Q.size(), [&](size_t i) { const int f = Q[i]; const V3 a = F[f].a, b = F[f].b, c = F[f].c, m = (a + b + c) * (1 / 3.f), n = normal[f]; V3 at[7] = {m, a, b, c, (a + b) * .5f, (b + c) * .5f, (c + a) * .5f}; vector<pair<V3, int>> met; bool open = false;
      for (auto &p : at) { p = m * .05f + p * .95f; if (!open) open = sky(p, f, 0, 1); }
      for (auto &p : at) if (!open) for (auto &d : D) { Hit h; if (dot(d, n) > .02f && T.walk(p + n * .004f, d, 160, h, any) && h.t > .006f && dot(normal[h.tri], d) < 0) met.push_back({p + n * .004f + d * h.t, h.tri}); }
      for (size_t k = 0; k < met.size() && !open; k++) open = sky(met[k].first, met[k].second, k % 3, 3);
      for (size_t k = 0; k < met.size() && !open; k += 1 + met.size() / 60) for (int j = k % 5; j < 96 && !open; j += 5) { const int g = met[k].second; const V3 o = met[k].first + normal[g] * .004f; Hit h; if (dot(D[j], normal[g]) > .02f && T.walk(o, D[j], 160, h, any) && dot(normal[h.tri], D[j]) < 0) open = sky(o + D[j] * h.t, h.tri, j % 6, 6); }
      out[i] = !open; }); write(av[4], out); return 0; }
  auto Q = read<Ask>(av[3]); vector<float> out(Q.size() * 2); const V3 SUN{1.655f, 1.12f, .60f}, SKY{.42f, .47f, .55f}, sun = unit({-.573f, .454f, .683f});
  spread(Q.size(), [&](size_t i) { auto &q = Q[i]; V3 n = unit(q.n), o = q.p + n * .012f, back{0, 0, 0}; float sky = 0; mt19937 g(q.seed); uniform_real_distribution<float> R(0, 1);
    V3 t = unit(fabs(n.y) < .9f ? cross(n, {0, 1, 0}) : cross(n, {1, 0, 0})), b = cross(n, t); float turn = R(g);
    for (int k = 0; k < q.rays; k++) { float a = 6.28318f * (k * .618034f + turn), r = sqrt((k + .5f) / q.rays), z = sqrt(max(0.f, 1 - r * r)); V3 d = t * (r * cos(a)) + b * (r * sin(a)) + n * z; Hit h;
      if (!T.walk(o, d, 90, h, [](const Hit &) { return 1; })) { sky += d.y > -.05f ? 1 : 0; continue; }
      V3 m = normal[h.tri]; if (dot(m, d) > 0) m = m * -1; V3 e = o + d * h.t + m * .01f; float c = dot(m, sun); Hit s; V3 E = SKY * .45f; if (c > 0 && !T.walk(e, sun, 120, s, [](const Hit &) { return 2; })) E = E + SUN * c;
      back = back + E * F[h.tri].color; }
    out[i * 2] = sky / q.rays; out[i * 2 + 1] = (back.x * .3f + back.y * .59f + back.z * .11f) / q.rays; }); write(av[4], out);
}'''

unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
far = lambda p: np.hypot(p[..., 0], p[..., 2])
linear = lambda h: np.where((v := np.array([h >> 16, h >> 8 & 255, h & 255]) / 255) < .04045, v / 12.92, ((v + .055) / 1.055) ** 2.4)
stored = lambda c: np.round(255 * np.sqrt(np.clip(c, 0, 1)))  # a colour as the points keep it


class Mesh:
    def __init__(s, path):
        s.path, s.new, s.touched, s.fresh = path, [], [np.zeros((0, 3))], {}
        d = zlib.decompress(open(path, 'rb').read(), -15); assert d[:4] == b'CAT1'
        heads = np.frombuffer(d, HEAD, int.from_bytes(d[4:8], 'little'), 8); at = 8 + heads.nbytes
        v = np.frombuffer(d, POINT, int(heads['vc'].sum()), at); i = np.frombuffer(d, '<u4', -1, at + v.nbytes)
        s.parts = {h['name'].decode(): [v[h['v0']:h['v0'] + h['vc']].copy(), i[h['i0']:h['i0'] + h['ic']].reshape(-1, 3).copy()] for h in heads}

    def each(s, *kinds):  # name, corners of every face, their colours
        for name, (v, i) in list(s.parts.items()):
            if name.split('.')[0] in kinds: yield name, v['p'][i].astype(float), v['c'][i][:, :, :3]

    def drop(s, name, gone, seen=True):
        v, i = s.parts[name]; s.touched.append(v['p'][i[gone & seen]].reshape(-1, 3)); s.parts[name][1] = i[~gone]

    def twin(s, name, faces):  # the other side of these faces
        v, i = s.parts[name]; ix = i[faces][:, [0, 2, 1]]; used, back = np.unique(ix, return_inverse=True); w = v[used].copy(); w['n'] = -w['n']
        s.fresh.setdefault(name, len(v)); s.parts[name] = [np.concatenate([v, w]), np.concatenate([i, (back.reshape(-1, 3) + len(v)).astype('<u4')])]

    def spin(s, P, c, a, aside):  # these parts, round an upright line through c, and a little to the side
        r = np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
        for name, f, *_ in P:
            v, i = s.parts[name]; k = np.unique(i[f]); s.touched.append(v['p'][k].astype(float)); v['p'][k] = (v['p'][k] - c) @ r + c + aside; s.touched.append(v['p'][k].astype(float))
            for w in 'ntb': v[w][k, :3] = np.round(v[w][k, :3] @ r)

    def put(s, model, scale, turn, move):  # a model of `models()`, turned and standing there
        for kind, p, n, c, i in model: p, n = p * scale @ turn + move, n @ turn; s.new.append(([kind] * len(i), p[i], n[i], np.zeros((*i.shape, 2)), c[i], np.zeros((len(i), 3))))

    # A flat face that looks `toward`, its corners in turn. `n` and `uv` may say more than the shape does; `more` is what a facade keeps besides
    def face(s, kind, corners, color, toward, uv=None, n=None, more=None):
        p = np.asarray(corners, float); uv = np.zeros((len(p), 2)) if uv is None else np.asarray(uv, float); flat = np.cross(p[1] - p[0], p[2] - p[0]); side = -1 if flat @ toward < 0 else 1
        n = np.repeat(unit(flat)[None] * side, len(p), 0) if n is None else np.asarray(n, float)
        t = np.array([[0, k, k + 1] if side > 0 else [0, k + 1, k] for k in range(1, len(p) - 1)]); s.new.append(([kind] * len(t), p[t], n[t], uv[t], np.broadcast_to(color, (len(t), 3, 3)), np.broadcast_to(more or (0, 0, 0), (len(t), 3))))

    def settle(s):  # the new faces become points as in bake.cpp, in the piece of their kind and quarter
        if not s.new: return
        kinds, P, N, UV, C, M = (np.concatenate([q[k] for q in s.new]) for k in range(6)); s.new = []
        q = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) ** 2).sum(1) > 1e-14; kinds, P, N, UV, C, M = kinds[q], P[q], N[q], UV[q], C[q], M[q]
        home = np.array([f"{k}.{'far' if far(m) > 60 else 'near'}.{int(m[0] > 0) + 2 * int(m[2] > 0)}" for k, m in zip(kinds, P.mean(1))])
        for name in np.unique(home):
            q = home == name; k = name.split('.')[0]; p, n, uv = P[q], N[q], UV[q] * (k not in BARE); e, g = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
            (a, b), (c, d) = (uv[:, 1] - uv[:, 0]).T, (uv[:, 2] - uv[:, 0]).T; D = a * d - b * c; ok = np.abs(D) > 1e-12; D = np.where(ok, D, 1)[:, None]
            tu = np.where(ok[:, None], (e * d[:, None] - g * b[:, None]) / D, np.cross([0, 1., 0], n[:, 0])); tv = np.where(ok[:, None], (g * a[:, None] - e * c[:, None]) / D, [0, 1., 0])
            x = np.zeros_like(n) if k in SMOOTH else tu[:, None] - n * (tu[:, None] * n).sum(2, keepdims=True); flat = (x * x).sum(2, keepdims=True) < 1e-12
            x = np.where(flat, unit(np.where(np.abs(n[:, :, 1:2]) < .9, np.cross([0, 1., 0], n), [1., 0, 0])), unit(x)); hand = np.where((np.cross(n, x) * tv[:, None]).sum(2) < 0, -1, 1)
            o = np.zeros(p.shape[:2], POINT); r = lambda v: np.round(np.clip(v, -1, 1) * 127); o['p'] = p; o['n'][..., :3] = r(n); o['n'][..., 3] = hand * 127; o['t'][..., :3] = r(x); o['b'][..., :3] = r(np.cross(n, x) * hand[..., None])
            o['uv'] = uv; o['uv'][..., 1] = 1 - uv[..., 1] if KINDS[k][1] else uv[..., 1]; o['c'][..., :3] = stored(C[q]); o['c'][..., 3] = 255
            if k == 'facade': o['e'] = M[q][:, None, :2]; o['c'][..., 3] = np.round(255 * M[q][:, 2:] / 160)
            one, ix = np.unique(o.reshape(-1).view('V44'), return_inverse=True); v, i = s.parts.get(name, [np.zeros(0, POINT), np.zeros((0, 3), '<u4')])
            s.fresh.setdefault(name, len(v)); s.parts[name] = [np.concatenate([v, one.view(POINT)]), np.concatenate([i, (ix.reshape(-1, 3) + len(v)).astype('<u4')])]; s.touched.append(p.reshape(-1, 3))

    def trace(s, what, faces, asks, kind):
        with tempfile.TemporaryDirectory() as t:
            if not hasattr(Mesh, 'tool'): Mesh.tool = tempfile.mkdtemp(); open(Mesh.tool + '/t.cpp', 'w').write(TRACE); subprocess.check_call(['g++', '-O3', '-std=c++17', '-pthread', '-I' + here, Mesh.tool + '/t.cpp', '-o', Mesh.tool + '/t'])
            faces.astype('<f4').tofile(t + '/faces'); asks.tofile(t + '/asks'); subprocess.check_call([Mesh.tool + '/t', what, t + '/faces', t + '/asks', t + '/out']); return np.fromfile(t + '/out', kind)

    def soup(s, *without):  # every face near enough: corners and colour, and which face of which piece it is
        P, who = [], []
        for name, k in sorted((name, k) for k, name in enumerate(s.parts)):  # always in one order, so the next run meets the same faces first
            v, i = s.parts[name]; kind = name.split('.')[0]; q = np.flatnonzero(far(v['p'][i[:, 0]]) < 105) if kind not in without else []
            if len(q): P.append(np.concatenate([v['p'][i[q]].reshape(-1, 9), (v['c'][i[q, 0], :3] / 255.) ** 2 * KINDS[kind][0]], 1)); who.append(np.stack([np.full(len(q), k), q], 1))
        return np.concatenate(P), np.concatenate(who)

    def finish(s):  # what is new, and what stands beside a change, gets its light; then the file is packed as pack.py does it
        s.settle(); cell = lambda p: np.floor(p * 2).astype(np.int64) @ [1, 4096, 4096 ** 2]; t = np.concatenate(s.touched)
        around = np.unique(np.concatenate([cell(t + np.array([x, y, z]) * .5) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1)])); asks, whose = [], []
        for name, (v, i) in s.parts.items():
            if name.split('.')[0] in UNLIT: continue
            used = np.zeros(len(v), bool); used[i] = True; q = np.flatnonzero(used & (far(v['p']) < 90) & ((np.arange(len(v)) >= s.fresh.get(name, len(v))) | np.isin(cell(v['p'].astype(float)), around)))
            a = np.zeros(len(q), [('p', '<f4', 3), ('n', '<f4', 3), ('rays', '<i4'), ('seed', '<i4')]); a['p'] = v['p'][q]; a['n'] = v['n'][q, :3] / 127.; a['rays'] = np.where(far(v['p'][q]) < 55, 128, 32); a['seed'] = q * 7 + 1; asks.append(a); whose.append((name, q))
        lit = s.trace('light', s.soup('leaf', 'hill', 'grass')[0], np.concatenate(asks), '<f4').reshape(-1, 2); n = 0
        for name, q in whose: v = s.parts[name][0]; v['c'][q, 3] = np.round(255 * np.clip(lit[n:n + len(q), 0], 0, 1)); v['e'][q, 0] = lit[n:n + len(q), 1]; n += len(q)
        v0, i0, size = s.pack(); print(f'{n} points lit, {v0} points, {i0 // 3} triangles, {size / 1e6:.1f} MB')

    def pack(s):  # the file as pack.py writes it
        heads, points, index, v0, i0 = [], [], [], 0, 0
        for name in sorted(s.parts):
            v, i = s.parts[name]; keep, i = np.unique(i, return_inverse=True); v = v[keep]; i = i.astype('<u4').reshape(-1)
            if not len(i): continue
            heads.append(np.array((name.encode(), v0, len(v), i0, len(i), tuple(v['p'].min(0)), tuple(v['p'].max(0))), HEAD).tobytes()); points.append(v.tobytes()); index.append(i.tobytes()); v0 += len(v); i0 += len(i)
        z = zlib.compressobj(9, wbits=-15); whole = z.compress(b'CAT1' + np.uint32(len(heads)).tobytes() + b''.join(heads + points + index)) + z.flush()
        open(s.path, 'wb').write(whole); return v0, i0, len(whole)


def joined(P):  # which faces hang together by their corners: one number for each part
    key = np.unique(np.round(P.reshape(-1, 3) * 500).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1, 3); of = np.arange(key.max() + 1)
    while True:
        low = of.copy(); np.minimum.at(low, key, np.repeat(of[key].min(1)[:, None], 3, 1)); low = low[low]
        if (low == of).all(): return of[key[:, 0]]
        of = low


def parts(m, *kinds):  # everything that hangs together in these kinds: its piece, its faces, their points, its box and its mean colour
    out = []
    for name, p, c in m.each(*kinds):
        g = joined(p); order = np.argsort(g, kind='stable')
        for f in np.split(order, np.flatnonzero(np.diff(g[order])) + 1): out.append((name, f, p[f].reshape(-1, 3), p[f].min((0, 1)), p[f].max((0, 1)), (c[f, 0] / 255.).mean(0) ** 2))
    return out


def inset(p, d):  # an outline moved inward by d, as `inset` of the web game does it
    a, b = np.roll(p, 1, 0), np.roll(p, -1, 0); n = lambda q: unit(np.stack([-q[:, 1], q[:, 0]], 1)); n1, n2 = n(p - a), n(b - p)
    return p + (n1 + n2) * d * np.minimum(2.2, 1 / np.maximum(.3, 1 + (n1 * n2).sum(1)))[:, None]


def depth(p, q):  # how far the points q (x, z) lie out of the outline p; less than nothing inside
    a, b = p, np.roll(p, -1, 0); e = b - a; w = q[..., None, :] - a; t = np.clip((w * e).sum(-1) / (e * e).sum(-1), 0, 1); d = np.linalg.norm(w - e * t[..., None], axis=-1).min(-1)
    x, z = q[..., None, 0], q[..., None, 1]; cross = ((a[:, 1] > z) != (b[:, 1] > z)) & (x < (b[:, 0] - a[:, 0]) * (z - a[:, 1]) / np.where(b[:, 1] == a[:, 1], 1, b[:, 1] - a[:, 1]) + a[:, 0]); return np.where(cross.sum(-1) % 2, -d, d)


class Side:  # one side of a house, as the exporter walks it: u along it, y up, d out of the wall
    def __init__(s, m, a, b):
        s.m, s.a = m, a; s.long = np.linalg.norm(b - a); e = (b - a) / max(s.long, 1e-9); s.along = e; s.out = np.array([-e[1], e[0]]); s.frame = np.array([[e[0], 0, e[1]], [0, 1, 0], [-e[1], 0, e[0]]])

    def u(s, q): return (q - s.a) @ s.along
    def at(s, u, d): return s.a + s.along * u + s.out * d  # on the map
    def face(s, kind, q, color, toward, scale=1, slip=(0, 0), grain=False, **more):
        q = np.asarray(q, float); t = np.asarray(toward, float); k = [0, 2] if abs(t[1]) > .7 else [2, 1] if abs(t[0]) > .7 else [0, 1]
        s.m.face(kind, q @ s.frame + [s.a[0], 0, s.a[1]], color, t @ s.frame, (q[:, k[::-1] if grain else k] + slip) * scale, **more)


def sides(m, p, outer, inner, d0, d1):  # every side of an outline with the two lines its corners are cut along: where each is at depth d0 (inner) and d1 (outer)
    for e in range(len(p)):
        f = (e + 1) % len(p); s = Side(m, p[f], p[e])
        if s.long >= .05: yield s, [np.array([s.u(inner[k]), s.u(outer[k])]) for k in (f, e)], lambda line, d: line[0] + (line[1] - line[0]) * (d - d0) / (d1 - d0)


def cut(ends, step, dice=None):  # lines across a side, about `step` apart
    a, b = ends[0].max(), ends[1].min(); n = max(1, round((b - a) / step)); k = np.arange(1, n) + (dice.uniform(-.12, .12, n - 1) if dice else 0); return [ends[0]] + [np.array([c, c]) for c in a + (b - a) * k / n] + [ends[1]]


class Place:
    def __init__(s, path):
        s.houses = json.load(open(path)); g = s.houses['ground']; s.solids = np.array([q[:4] + [q[4] if len(q) > 4 else 1.5] for q in s.houses['solids']]); s.g, s.houses = g, s.houses['houses']; s.h = np.array(g['h']).reshape(-1, g['n'])
        for h in s.houses: h['p'] = np.array(h['p']); h['wall'] = h['top'] + h['rim']; h['far'] = max(0., depth(h['p'], np.zeros(2)))

    def ground(s, q):
        step = s.g.get('step', 1); u = np.clip((q[..., 0] - s.g['x']) / step, 0, s.h.shape[1] - 1.001); v = np.clip((q[..., 1] - s.g['z']) / step, 0, s.h.shape[0] - 1.001); i, j = u.astype(int), v.astype(int); a, b = u - i, v - j; h = s.h
        return (h[j, i] * (1 - a) + h[j, i + 1] * a) * (1 - b) + (h[j + 1, i] * (1 - a) + h[j + 1, i + 1] * a) * b

    def covered(s, h, q, y):  # is this place on the map, at this height, inside another house?
        return any(o is not h and y < o['wall'] and depth(o['p'], q) < 0 for o in s.houses)

    def eyes(s):  # where the camera behind a cat can be: over the lanes, over flat roofs and over tiles, one a metre, and in the air beside a house it leaps from
        r = np.arange(-REACH, REACH + 1.); q = np.stack(np.meshgrid(r, r), -1).reshape(-1, 2); q = q[np.hypot(*q.T) < REACH]; y = s.ground(q); ok = np.ones(len(q), bool)
        for h in s.houses:
            d = depth(h['p'], q); on = d < 0
            if h['tris']:
                for t in np.array(h['tris']):
                    a, b, c = t; D = (b[0] - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (b[2] - a[2])
                    if abs(D) < 1e-9: continue
                    u = ((q[:, 0] - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (q[:, 1] - a[2])) / D; v = ((b[0] - a[0]) * (q[:, 1] - a[2]) - (q[:, 0] - a[0]) * (b[2] - a[2])) / D; k = (u >= 0) & (v >= 0) & (u + v <= 1); y[k] = np.maximum(y[k], (a[1] + u * (b[1] - a[1]) + v * (c[1] - a[1]))[k])
            else: y[on] = np.maximum(y[on], h['top'])
        for h in s.houses: d = depth(h['p'], q); ok &= ~((d > -.35) & (d < .15) & (y < h['wall'] + .3))  # no camera fits into a wall
        high = y > s.ground(q) + .5; e = np.concatenate([np.stack([q[:, 0], y + up, q[:, 1]], 1)[ok & (~high | (up < 3))] for up in (.37, .83, 1.52, 2.6, 4.2, 6)]); a = s.solids
        inside = ((e[:, None, 0] - a[:, 0]) ** 2 + (e[:, None, 2] - a[:, 2]) ** 2 < (a[:, 3] + .05) ** 2) & (e[:, None, 1] > a[:, 1] - .5) & (e[:, None, 1] < a[:, 1] + a[:, 4]); return e[~inside.any(1)]


# ---- The stones on a low wall round a flat roof: closed on every side, and their top is what the cat stands on.
THICK, OUT, IN, EDGE, JOINT = .07, .05, .29, .008, .005  # slabs 7 cm thick that stand 5 cm out of the wall on both sides (it is 24 cm wide), with a cut edge, and mortar between them
def copings(m, place, check):
    n = 0
    for k, h in enumerate(place.houses):
        p, top = h['p'], h['wall']; old, tone, laid = [], [], False
        if not h['rim'] or h['far'] > 75: continue
        for kind, heights in ('roof', [top]), ('plaster', [top - .03, top + .09, top]):
            for name, q, _ in m.each(kind):
                flat = np.flatnonzero((np.abs(q[:, :, 1, None] - heights).min(2) < .003).all(1)); d = depth(p, q[flat][:, :, [0, 2]]); flat = flat[((d > -.55) & (d < .12)).all(1)]  # at a sharp corner the wall is twice as wide
                if kind == 'plaster': new = (np.abs(q[flat][:, :, 1] - top) < .003).all(1); laid |= new.any(); flat = flat[~new]
                if len(flat): old.append((kind, name, flat))
        if not old or h['far'] > REACH and all(q[0] == 'roof' for q in old): continue
        n += 1
        if check: continue
        for name, q, c in m.each('wall'): tone.append(c[((np.abs(depth(p, q[:, :, [0, 2]])) < .01) & (np.abs(q[:, :, 1] - top) < .9)).all(1)].reshape(-1, 3))
        for kind, name, flat in old: gone = np.zeros(len(m.parts[name][1]), bool); gone[flat] = True; m.drop(name, gone)
        if laid: continue  # its stones are there, only something of the old top was left
        tone = (np.median(np.concatenate(tone), 0) / 255) ** 2; pale = tone * [.93, .98, 1.06]  # the stone of the wall under it, seen through the picture of a smoother face
        dice = np.random.default_rng(k); y0, y1 = top - THICK, top
        for s, ends, u in sides(m, p, inset(p, -OUT), inset(p, IN), -IN, OUT):
            def stone(l, r, y0, y1, d0, d1, edge, c, slip):
                P = lambda q, y, d: (u(q, d), y, d); ring = [((y1, d0 + edge), (0, 1, 0)), ((y1, d1 - edge), (0, .8, .6)), ((y1 - edge, d1), (0, 0, 1)), ((y0, d1), (0, -1, 0)), ((y0, d0), (0, 0, -1)), ((y1 - edge, d0), (0, .8, -.6))]
                for (A, no), (B, _) in zip(ring, ring[1:] + ring[:1]):
                    if A != B: s.face('plaster', [P(l, *A), P(r, *A), P(r, *B), P(l, *B)], c, no, .5, slip)
                for q, no in ((l, (-1, 0, 0)), (r, (1, 0, 0))): s.face('plaster', [P(q, *a) for a, _ in ring[::-1]], c, no, .5, slip)
            lines = cut(ends, .62, dice)
            for l, r in zip(lines, lines[1:]): stone(l + JOINT / 2, r - JOINT / 2, y0, y1, -IN, OUT, EDGE, pale * dice.uniform(.86, 1.04), dice.uniform(0, 9, 2))
            stone(ends[0], ends[1], y0 + .006, y1 - .004, .010 - IN, OUT - .010, 0, pale * .5, (0, 0))
    return n


# ---- A side of a house that was left out, since a lower house stands on the same line: one looks into the house over the lower roof.
def walls(m, place, check):
    n = 0; F = np.concatenate([p for _, p, _ in m.each('wall', 'facade')]); Q = [(q, m.parts[name], p) for name, p, _ in m.each('facade') for q in [np.arange(len(p))]]
    for h in place.houses:
        p, top = h['p'], h['wall']
        if h['far'] > 75 or len(p) < 4 or np.ptp(p, 0).max() < 2: continue
        for e in range(len(p)):
            s = Side(m, p[(e + 1) % len(p)], p[e])
            if s.long < .5 or s.out @ s.a > EYES[0]: continue  # too short, or turned away from every eye
            on = F[(np.abs((F[:, :, [0, 2]] - s.a) @ s.out) < .02).all(1)]; u = (on[:, :, [0, 2]] - s.a) @ s.along; bare = 0
            for f in (.1, .3, .5, .7, .9):
                for y in (top - .1, top - 1.2, top - 2):
                    if place.covered(h, s.at(f * s.long, .3), y): continue
                    a = np.stack([u, on[:, :, 1]], 2) - [f * s.long, y]; b = np.roll(a, -1, 1); c = a[:, :, 0] * b[:, :, 1] - a[:, :, 1] * b[:, :, 0]; bare += 100 if ((c >= 0).all(1) | (c <= 0).all(1)).any() else 1
            if not 0 < bare < 100: continue
            n += 1
            if check: continue
            for q, (v, i), P in Q:  # its other sides know its colour, its height and the dice of its windows
                hit = np.flatnonzero((np.abs(depth(p, P[:, :, [0, 2]])) < .02).all(1) & (P[:, :, 1].max(1) > top - .05))
                if len(hit): w = v[i[hit[0], 0]]; break
            else: continue
            high = float(w['e'][1]); y0, y1 = float(P[hit[0], :, 1].min()), top; up = high + h['rim']
            m.face('facade', [np.insert(s.at(a, 0), 1, y) for a, y in ((0, y0), (s.long, y0), (s.long, y1), (0, y1))], (w['c'][:3] / 255.) ** 2, np.insert(s.out, 1, 0), [(0, -1 / 3), (s.long / 3, -1 / 3), (s.long / 3, up / 3), (0, up / 3)], more=(s.long, high, float(w['c'][3]) / 255 * 160 + 1.3))
    return n


# ---- Eaves: the tiles stood out of the wall like paper, with nothing under them. Boards on rafters, a board along the end and a gutter of zinc.
def eaves(m, place, check):
    n = 0; pipe = np.array([(q[3] + q[4]) / 2 * [1, 0, 1] + q[4] * [0, 1, 0] for q in parts(m, 'metal') if q[4][1] - q[3][1] > 1.5 and (q[4] - q[3])[[0, 2]].max() < .16])
    under = np.concatenate([p for _, p, _ in m.each('wood')]); under = under.mean(1)[np.cross(under[:, 1] - under[:, 0], under[:, 2] - under[:, 0])[:, 1] < 0]
    for k, h in enumerate(place.houses):
        if not h['tris'] or h['far'] > 62: continue
        p, y = h['p'], h['top']; d = depth(p, under[:, [0, 2]]); near = h['far'] < REACH
        if ((np.abs(under[:, 1] - y + .15) < .12) & (d > .05) & (d < .4)).sum() > 3: continue
        n += 1
        if check: continue
        dice = np.random.default_rng(1000 + k); paint = [(.62, .50, .40), (.48, .37, .28), (.80, .78, .74), (.36, .44, .40)][dice.integers(4)]; wood = np.array(paint) * dice.uniform(.85, 1.1); zinc = np.array([.36, .36, .35]); D = .42
        low = lambda d: y - .035 - .2 * d / D  # the under side of the boards that carry the tiles
        for s, ends, u in sides(m, p, inset(p, -D), p, 0, D):
            lines = cut(ends, 2.4)
            for l, r in zip(lines, lines[1:]):
                if all(place.covered(h, s.at(u(l, c) * (1 - w) + u(r, c) * w, c), y - .15) for w in (.02, .25, .5, .75, .98) for c in (.03, .3, D)): continue
                P = lambda q, y, d: (u(q, d), y, d); slip = dice.uniform(0, 5, 2)
                def strip(kind, a, b, toward, c, **more): s.face(kind, [P(l, *a), P(r, *a), P(r, *b), P(l, *b)], c, toward, .7, slip, **more)
                strip('wood', (low(0), 0), (low(D - .02), D - .02), (0, -1, 0), wood * .9)                                                 # boards
                strip('wood', (y - .2, D), (y - .31, D), (0, 0, 1), wood); strip('wood', (y - .31, D), (y - .31, D - .02), (0, -1, 0), wood); strip('wood', (y - .31, D - .02), (low(D - .02), D - .02), (0, 0, -1), wood)  # the board along their ends
                if not near: continue
                arc = [(y - .225 - .055 * np.sin(t), D + .058 - .055 * np.cos(t)) for t in np.linspace(0, np.pi, 5)]                       # a half round gutter
                for a, b in zip(arc, arc[1:]): t = np.array([0, (a[0] + b[0]) / 2 - y + .225, (a[1] + b[1]) / 2 - D - .058]); strip('metal', a, b, t, zinc); strip('metal', a, b, -t, zinc * .6)
            for q in pipe[np.abs(pipe[:, 1] - y + .1) < .04] if near else ():  # a pipe on this wall is led out to the gutter
                c, d = s.u(q[[0, 2]]), (q[[0, 2]] - s.a) @ s.out; at = lambda y, d: np.insert(s.at(c, d), 1, y)
                if .02 < d < .15 and 0 < c < s.long: bar(m, at(y - .26, D + .058), at(y - .36, D + .058), .034, zinc); bar(m, at(y - .34, D + .066), at(y - .86, d), .034, zinc)
            a, b = ends[0].max() + .06, ends[1].min() - .06; w, E = .035, D - .02
            for c in np.linspace(a, b, max(1, round((b - a) / .8)) + 1) if near else ():                                                     # rafters
                if place.covered(h, s.at(c, .2), y - .15): continue
                q = lambda x, d, down: (x, low(d) - down * (1 - .35 * d / E), d); slip = dice.uniform(0, 5, 2)
                s.face('wood', [q(c - w, 0, .11), q(c + w, 0, .11), q(c + w, E, .11), q(c - w, E, .11)], wood, (0, -1, 0), .7, slip, True)
                for x in (-w, w): s.face('wood', [q(c + x, 0, 0), q(c + x, E, 0), q(c + x, E, .11), q(c + x, 0, .11)], wood, (np.sign(x), 0, 0), .7, slip)
    return n


# ---- Washing: flat coloured boards on a line, some of them with no line at all. Cloth that folds, hangs over a line that sags, and is held by pegs.
DYES = [0xf4f2ea, 0x4d7fa8, 0xb8433a, 0xe9e3cf, 0xe8b04a, 0xf6f4ee, 0x5d8f7a, 0xdfe6ea, 0xf4efe4, 0x9fb7c8, 0xd9b36a, 0xf7f3ea, 0xb5533f, 0xe8dcc2, 0x5f7f79]  # city.js, nahlaot.js
WHITE, CREAM, SKY, NAVY, RUST, SAND, GREY = (np.array(c) for c in ([.80, .79, .76], [.72, .66, .54], [.34, .46, .60], [.045, .065, .13], [.40, .13, .08], [.55, .38, .15], [.24, .25, .27]))


class Line:  # a line between two points; u runs along it, `out` is one of its two sides
    def __init__(s, m, a, b, sag): s.m, s.a, s.b, s.sag = m, np.asarray(a, float), np.asarray(b, float), sag; s.long = np.linalg.norm(s.b - s.a); s.along = unit((s.b - s.a) * [1, 0, 1]); s.out = np.array([-s.along[2], 0, s.along[0]])
    def at(s, u): t = np.asarray(u, float)[..., None] / s.long; return s.a + (s.b - s.a) * t - [0, 4 * s.sag, 0] * t * (1 - t)

    def rope(s, r, color, n=14):
        u = np.linspace(0, s.long, n + 1); ring = [s.out * np.cos(t) * r + np.array([0, np.sin(t) * r, 0]) for t in np.arange(4) * np.pi / 2]; P = s.at(u)
        for a, b in zip(P, P[1:]):
            for q, w in zip(ring, ring[1:] + ring[:1]): s.m.face('plain', [a + q, b + q, b + w, a + w], color, q + w)

    def cloth(s, across, down, color, dice, layer=0, warp=lambda u, y: (u, y), phase=None, both=True):
        """A piece of cloth: `across` along the line, `down` from it. Its folds deepen towards the hem, and a light wind leans all of it one way."""
        u, y = np.meshgrid(across, down); a, b, c = dice.uniform(0, 6.3, 3) if phase is None else phase; w = across[-1] - across[0]
        fold = (.002 + .022 * (y / 1.0) ** .8) * (np.sin(u * 27 + a + y * 1.3) + .5 * np.sin(u * 44 + b - y * 2.1)) + .05 * y ** 2 + layer * (.005 + .014 * y); mid = (across[0] + across[-1]) / 2
        x, z = warp(mid + (u - mid) * (1 - .05 * y), y); P = s.at(x) + s.out * fold[..., None] - np.array([0, 1, 0]) * z[..., None]
        n = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); n = n * np.sign((n * s.out).sum(-1, keepdims=True).mean() or 1); side = np.sign(layer) or 1
        for j in range(len(down) - 1):
            for i in range(len(across) - 1):
                k = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]; q = np.array([P[t] for t in k]); v = np.array([n[t] for t in k]); paint = color(i / (len(across) - 1), j / (len(down) - 1)) if callable(color) else color
                for f in (1, -1) if both else (side,): s.m.face('plain', q + v * f * .0008, paint, v.mean(0) * f, n=v * f)

    def peg(s, u):
        p = s.at(u); a, o, y = s.along * .006, s.out * .009, np.array([0, .034, 0]); c = p - [0, .010, 0]
        for no, x, z in ((o, a, y), (-o, a, y), (a, o, y), (-a, o, y), (y, a, o), (-y, a, o)): s.m.face('plain', [c + no - x - z, c + no + x - z, c + no + x + z, c + no - x + z], [.46, .32, .18], no)

    # What hangs there. Each takes the place where it begins and gives back how wide it is
    def over(s, u, w, front, back, color, dice, fine):  # thrown over the line, like a sheet or a towel
        x = np.linspace(u, u + w, max(3, round(w / (.045 if fine else .2))) + 1); way = dice.uniform(0, 6.3, 3); rows = [0, .05, .22, .45, .7, .90, 1] if fine else [0, .5, 1]
        s.cloth(x, np.array(rows) * front, color, dice, 1, phase=way, both=True); s.cloth(x, np.array(rows) * back, color, dice, -1, phase=way, both=False)
        for k in np.linspace(u + .04, u + w - .04, 2 + (w > 1)) if fine else (): s.peg(k)
        return w

    def cut(s, u, w, long, half, color, dice, fine, pegs=2):  # hung by its hem; `half`: how wide it is at some heights, as (part of the way down, half its width)
        sag = lambda x, y: (x, y + .020 * np.sin(np.clip((x - u - .02) / (w - .04), 0, 1) * np.pi) ** 2 * np.exp(-y * 9)); t, r = np.array(half).T; rows = np.unique(np.concatenate([t, np.linspace(0, 1, 6 if fine else 3)])); across = np.linspace(-1, 1, (max(4, round(w / .05)) if fine else 3) + 1); mid = u + w / 2
        wide = np.interp(rows, t, r) / max(r); s.cloth(mid + across * max(r), rows * long, color, dice, warp=lambda x, y: sag(mid + (x - mid) * np.interp(y / long, rows, wide), y))
        for k in (np.linspace(mid - half[0][1] + .03, mid + half[0][1] - .03, pegs) if pegs > 1 else [mid]) if fine else (): s.peg(k)
        return w

    def shirt(s, u, color, dice, fine):  # upside down, so its sleeves hang by the neck
        s.cut(u + .13, .54, .70, [(0, .27), (.62, .26), (.80, .25), (.96, .13), (1, .08)], color, dice, fine)
        for k in (-1, 1): mid = u + .40 + k * .30; top = .44; s.cloth(np.linspace(mid - .075, mid + .075, 4 if fine else 2), np.linspace(0, .34, 4 if fine else 2), color, dice, warp=lambda x, y, k=k: (x + k * y * .10, y + top + np.abs(x - mid + k * .075) * .5))
        return .80

    def trousers(s, u, color, dice, fine):
        s.cut(u, .42, .30, [(0, .20), (1, .21)], color, dice, fine)
        for k in (-1, 1): mid = u + .21 + k * .105; s.cloth(np.linspace(mid - .10, mid + .10, 5 if fine else 2), np.linspace(0, .72, 6 if fine else 2), color, dice, warp=lambda x, y, k=k: (mid + (x - mid) * (1 - .25 * y) + k * .03 * y, y + .29))
        return .42

    def socks(s, u, color, dice, fine):
        for k in (0, 1): mid = u + .05 + k * .13; s.cloth(np.linspace(mid - .042, mid + .042, 4), np.linspace(0, .32, 6), color, dice, warp=lambda x, y: (x + np.clip(y - .19, 0, 1) * .55, y)); s.peg(mid) if fine else None
        return .24

    def fill(s, dice, fine):  # a week's washing, until the line is full
        stripe = lambda a, b: lambda x, y: b if .70 < y < .78 or .84 < y < .88 else a
        check = lambda a, b: lambda x, y: b if (int(x * 8.99) + int(y * 5.99)) % 2 else a
        edge = lambda a, b: lambda x, y: b if x < .08 or x > .86 or y > .85 else a
        bag = [lambda u: s.over(u, 1.35, .98, .84, WHITE, dice, fine), lambda u: s.shirt(u, WHITE, dice, fine), lambda u: s.over(u, .52, .66, .52, stripe(CREAM, RUST), dice, fine), lambda u: s.trousers(u, NAVY, dice, fine), lambda u: s.shirt(u, SKY, dice, fine),
               lambda u: s.cut(u, .50, .70, [(0, .25), (1, .25)], WHITE, dice, fine), lambda u: s.socks(u, GREY, dice, fine), lambda u: s.over(u, .52, .72, .50, stripe(SKY, WHITE), dice, fine), lambda u: s.cut(u, .44, .58, [(0, .22), (1, .22)], check(WHITE, SKY), dice, fine), lambda u: s.shirt(u, GREY, dice, fine),
               lambda u: s.over(u, .95, .70, .62, edge(CREAM, SAND), dice, fine), lambda u: s.trousers(u, GREY, dice, fine), lambda u: s.socks(u, WHITE, dice, fine), lambda u: s.cut(u, .50, .64, [(0, .25), (1, .25)], SAND, dice, fine)]
        wide = [1.35, .80, .52, .42, .80, .50, .24, .52, .44, .80, .95, .42, .24, .50]; left = list(dice.permutation(len(bag))); u = .22
        while True:
            fit = [k for k in left if u + wide[k] < s.long - .20]
            if not fit: return
            left.remove(fit[0]); u += bag[fit[0]](u) + dice.uniform(.06, .16)


def bar(m, a, b, r, color, kind='metal', n=8):  # a pipe from a to b, closed at both ends
    a, b = np.asarray(a, float), np.asarray(b, float); w = unit(b - a); x = unit(np.cross(w, [0, 1, 0] if abs(w[1]) < .9 else [1, 0, 0])); y = np.cross(w, x); ring = [(x * np.cos(t) + y * np.sin(t)) for t in np.arange(n) * 2 * np.pi / n]
    for q, v in zip(ring, ring[1:] + ring[:1]): m.face(kind, [a + q * r, b + q * r, b + v * r, a + v * r], color, q + v, n=[q, q, v, v])
    for e, no in ((a, -w), (b, w)): m.face(kind, [e + q * r for q in ring], color, no)


def washing(m, place, check):
    dyes = np.array([stored(linear(h)) for h in DYES]); irons = np.array([stored(linear(h)) for h in (0x80858a, 0xd8d8d2)]); P, who = [], []
    for name, p, c in m.each('plain'):
        n = unit(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])); long = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1); f = np.flatnonzero((np.abs(c[:, 0, None] - dyes).max(2) <= 1).any(1) & (np.abs(n[:, 1]) < .2) & (long > .7) & (long < 1.35))
        q = p[f]; f = f[np.ptp(q[:, :, 1], axis=1) > .55]; P.append(p[f]); who += [(name, k) for k in f]
    P = np.concatenate(P)
    if not len(P): return 0
    mid = P.mean(1); sets = []; free = np.ones(len(P), bool)
    while free.any():
        near = np.linalg.norm((mid - mid[np.flatnonzero(free)[0]])[:, [0, 2]], axis=1) < 5.5; near = np.linalg.norm((mid - mid[near & free].mean(0))[:, [0, 2]], axis=1) < 4.6; sets.append(np.flatnonzero(near & free)); free &= ~near
    if check: return len(sets)
    for number, f in enumerate(sorted(sets, key=lambda f: far(mid[f].mean(0)))):
        q = P[f]; n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); out = unit(n[np.argmax(np.linalg.norm(n, axis=1))] * [1, 0, 1]);  # the way the widest board looks
        along = np.array([out[2], 0, -out[0]]); c = q.reshape(-1, 3); u, d = c @ along, c @ out
        middle = along * (u.min() + u.max()) / 2 + out * (d.min() + d.max()) / 2; top = c[:, 1].max(); roof = np.ptp(d) > .3 or np.ptp(u) < 4; dice = np.random.default_rng(500 + number); fine = far(middle) < 62
        floor = max([h['top'] for h in place.houses if depth(h['p'], middle[[0, 2]]) < 0] or [top - 1.70])
        for name in {who[k][0] for k in f}: gone = np.zeros(len(m.parts[name][1]), bool); gone[[who[k][1] for k in f if who[k][0] == name]] = True; m.drop(name, gone)
        for name, p, col in m.each('plain', 'metal'):  # what is left of the boards, their ropes and, on a roof, their posts
            e = np.abs((p - middle) @ along).max(1), np.abs((p - middle) @ out).max(1); lo, hi = p[:, :, 1].min(1), p[:, :, 1].max(1); by = lambda list_, k: (np.abs(col[:, 0, None] - list_).max(2) <= 1).any(1) & k
            m.drop(name, by(dyes, (e[0] < 3.7) & (e[1] < .45) & (lo > top - 1.2) & (hi < top + .03)) | (by(irons, (e[0] < 2.0) & (e[1] < .45) & (lo > floor - .05) & (hi < top + .1)) if roof else (e[0] < 3.7) & (e[1] < .03) & (lo > top - .05) & (hi < top + .05)))
        post = lambda k, y, w=0: middle + along * k + out * w + [0, y, 0]
        if roof:  # two iron posts in blocks of concrete, an arm on each, a line on both ends of the arms
            for k in (-1.9, 1.9):
                bar(m, post(k, floor + .02), post(k, floor + 1.77), .022, [.20, .21, .21], n=8 if fine else 4); bar(m, post(k, floor + 1.72, -.37), post(k, floor + 1.72, .37), .014, [.20, .21, .21], n=6 if fine else 3); box(m, post(k, floor + .07), along, out, (.17, .08, .17), [.58, .56, .52])
            for w in (-.33, .33): line = Line(m, post(-1.9, floor + 1.735, w), post(1.9, floor + 1.735, w), .035); line.rope(.0035, [.62, .61, .57]); line.fill(dice, fine)
        else: line = Line(m, post(-3.56, top + .03), post(3.56, top + .03), .09); line.rope(.004, [.62, .61, .57], 24); line.fill(dice, fine)
    return len(sets)


def box(m, c, x, z, half, color, kind='plaster'):
    a = [x * half[0], np.array([0, half[1], 0]), z * half[2]]
    for k in range(3):
        for f in (1, -1): no, p, q = a[k] * f, a[(k + 1) % 3], a[(k + 2) % 3]; w = 2 * half[(k + 1) % 3], 2 * half[(k + 2) % 3]; m.face(kind, [c + no - p - q, c + no + p - q, c + no + p + q, c + no - p + q], color, no, np.array([(0, 0), (w[0], 0), w, (0, w[1])]) * .5)


# ---- Things that lost their legs, poles and pipes: the baker makes what lies far from an old course of fewer points, and here a cat comes near.
# The model itself is laid over what is left, tried from every side, and takes its place.
#        scales      the largest part that is left: height, width across, faces  how far its own parts may lie, across and up        up to where
WHOLE = {'boiler': ((1,), .58, (1.4, 2.0), (100, 130), lambda c: c.min() > .4, 1.6, 1.45, 62), 'dish': ((1.15,), 1.04, (1.2, 1.7), (250, 320), lambda c: c.min() > .4, 1.0, 1.45, 62),
         'ac': ((1,), .68, (.95, 1.35), (12, 40), lambda c: c.min() > .4, .8, .45, 50), 'chair': ((1, 1.05), .92, (.7, 1.15), (40, 80), lambda c: c.min() > .4, .5, .47, 50), 'crate': ((1, 1.05, 1.1), .33, (.7, 1.05), (55, 80), lambda c: c[1] > 5 * c[0], .4, .17, 50)}


def models():  # a/models.txt, as `readModels` of the web game reads it: {name: [(kind, points, normals, colours, faces)]}
    b = base64.b64decode(open(here + '/../../a/models.txt').read()); at = 4 + int.from_bytes(b[:4], 'big'); get = lambda t, q: np.frombuffer(b, t, q[1], at + q[0]).reshape(-1, 3)
    return {k: [({'bronze': 'metal'}.get(t, 'plain'), get('<i2', q['p']) / 8000, get('i1', q['n']) / 127, (get('u1', q['c']) / 255) ** 2, get('<u2', q['i']).astype(int)) for t, q in v.items()] for k, v in json.loads(b[4:at]).items()}


def fit(q, body):  # the turn and the place that lay the body over the points q: how far off, turn, place
    best = (9e9, 0, 0); few = body[::max(1, len(body) // 600)]; q = q[np.random.default_rng(1).permutation(len(q))[:400]]; about = lambda a: np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
    for a in np.arange(12) * np.pi / 6:
        move = (q.min(0) + q.max(0)) / 2 * [1, 0, 1] + q.min(0) * [0, 1, 0] - (body.min(0) + body.max(0)) / 2 * [1, 0, 1] @ about(a)
        for step in range(26):
            x = few if step < 20 else body; d = ((q[:, None] - (x @ about(a) + move)[None]) ** 2).sum(2); k = d.argmin(1); off = d[np.arange(len(q)), k]; ok = off < (.36 if step < 8 else .04 if step < 16 else .006)
            if ok.sum() < 9: break
            u, v = x[k[ok]], q[ok]; U, V = u - u.mean(0), v - v.mean(0); a = np.arctan2((U[:, 2] * V[:, 0] - U[:, 0] * V[:, 2]).sum(), (U[:, 0] * V[:, 0] + U[:, 2] * V[:, 2]).sum()); move = v.mean(0) - u.mean(0) @ about(a)
        off = np.minimum(off, .006).mean() ** .5
        if off < best[0]: best = (off, about(a), move)
    return best


def whole(m, place, check):
    P = parts(m, 'plain', 'metal'); lo, hi = np.array([q[3] for q in P]), np.array([q[4] for q in P]); mid, size, count = (lo + hi) / 2, hi - lo, np.array([len(q[1]) for q in P]); wide = np.hypot(size[:, 0], size[:, 2]); n, gone, have = 0, {}, None
    for name, (scales, tall, (a, b), (few, many), looks, across, up, limit) in WHOLE.items():
        left = [k for k in np.flatnonzero((np.abs(size[:, 1] - tall) < .03) & (wide > a) & (wide < b) & (count >= few) & (count <= many) & (far(mid) < limit)) if looks(P[k][5])]; n += len(left); placed = []
        if check or not left: continue
        have = have or models(); body = np.unique(np.concatenate([q[1] for q in have[name]]), axis=0)
        for k in left:
            own = np.flatnonzero((np.hypot(*(mid - mid[k])[:, [0, 2]].T) < across) & (np.abs(mid - mid[k])[:, 1] < up) & (count < 330)); q = np.unique(np.concatenate([P[j][2] for j in own]), axis=0); h = np.unique(P[k][2], axis=0)
            off, turn, move, scale = min((fit(np.concatenate([q] + [h] * (1 + len(q) // len(h))), body * s) + (s,) for s in scales), key=lambda r: r[0])  # the largest part counts for half: something else may stand close by
            move[1] = next((h['top'] for h in place.houses if not h['tris'] and abs(h['top'] - move[1]) < .05 and depth(h['p'], move[[0, 2]]) < 0), move[1])  # flat on its roof
            twice = any(np.linalg.norm(move - q) < .3 for q in placed); room = .35 if twice else .1  # two stood in one another
            for j in np.flatnonzero(np.hypot(*(mid - mid[k])[:, [0, 2]].T) < 2.5):
                q = (P[j][2] - move) @ turn.T
                if (q > body.min(0) * scale - room).all() and (q < body.max(0) * scale + room).all(): gone.setdefault(P[j][0], []).append(P[j][1])
            if os.environ.get('SAY'): print(' ', name, move.round(3), 'turned', np.degrees(np.arctan2(turn[2, 0], turn[0, 0])).round(1), 'scale', scale, 'off by', off.round(3))
            if twice: continue
            placed.append(move); m.put(have[name], scale, turn, move)
            for f in (1, -1) if name == 'chair' else (): a, b = (np.array(q) * [f, 1, 1] * scale @ turn + move for q in ((.238, .678, .236), (.172, .684, .268))); bar(m, a, b, .018 * scale, [.70, .70, .67], 'plain')  # its arms ended short of its back
    for name, f in gone.items(): q = np.zeros(len(m.parts[name][1]), bool); q[np.concatenate(f)] = True; m.drop(name, q)
    return n


# ---- Which way things look. Every collector looked to the north. They look to the sun, and a dish to the satellite of the television here: 4 degrees west
# (Amos), which is at 237 degrees from Jerusalem. North is -z. Each turns where it stands, so what the rules know of it stays true, but for a step aside.
ASIDE = {(-24.84, 3.65): (-.12, 0, 0), (-21.02, -21.84): (.02, 0, -.2)}  # turned on the spot, these two would lean on the water tank and on the heater beside them
def looks(m, place, check):
    m.settle(); P = parts(m, 'plain', 'metal'); lo, hi = np.array([q[3] for q in P]), np.array([q[4] for q in P]); mid, size, count = (lo + hi) / 2, hi - lo, np.array([len(q[1]) for q in P]); tall, wide = size[:, 1], np.hypot(size[:, 0], size[:, 2]); pale = np.array([q[5].min() for q in P]) > .35
    flat = lambda v: unit(v * [1, 0, 1]); beside = lambda k, d: np.hypot(*(mid - mid[k])[:, [0, 2]].T) < d; found = []  # where each stands, which way it looks, the line it turns round, how far, and the room it takes: across, along its look, up
    for k in np.flatnonzero((np.abs(tall - .59) < .045) & (wide > 1.35) & (wide < 2.05) & pale):  # the tank of a heater; its collector hangs below, on the side it looks to
        j = np.flatnonzero(beside(k, 1.2) & (np.abs(tall - 1.04) < .13) & (wide > 1.2) & (wide < 2.3) & (np.abs(mid[:, 1] - mid[k, 1] + .64) < .12))
        if len(j): w = flat(mid[j[np.argmin(np.abs(np.hypot(*(mid[j] - mid[k])[:, [0, 2]].T) - .85))]] - mid[k]); found.append((mid[k], w, mid[k] + w * .637, np.pi if w[2] < 0 else 0, (-.95, -.42, -1.5), (.95, 1.7, .52), 1.5))
    for k in np.flatnonzero((np.abs(tall - 1.06) < .03) & (count == 936) & pale):  # a dish: its pole stands behind, its ear is held in front
        pole, ear = (np.flatnonzero(beside(k, .7) & q) for q in ((np.abs(tall - 1.17) < .02) & (count == 20), count == 112))
        if len(pole) and len(ear): w = flat(mid[ear[0]] - mid[pole[0]]); a = np.radians(180 - 237) - np.arctan2(w[0], w[2]); c = mid[pole[0]] + w * .345; found.append((c, w, c, a if abs(np.sin(a / 2)) > .02 else 0, (-.68, -.6, -.7), (.68, .45, 1.5), 0))
    n = sum(q[3] != 0 for q in found); far_ = np.full((len(found) + 1, len(P)), 8.)
    if check or not n: return n
    for t, (at, w, c, a, low, high, front) in enumerate(found):  # what lies in the room of two belongs to the nearer one
        for j in np.flatnonzero((np.hypot(*(mid - at)[:, [0, 2]].T) < 2) & (np.abs(mid[:, 1] - at[1]) < 2)):
            q = (P[j][2] - at) @ np.array([[w[2], 0, -w[0]], w, [0, 1, 0]]).T; u, v = (mid[j] - at) @ [w[2], 0, -w[0]], (mid[j] - at) @ w
            if (q > low).all() and (q < high).all(): far_[t, j] = np.hypot(u, v - np.clip(v, 0, front))
    own = far_.argmin(0); own[far_.min(0) == 8] = -1
    for t, (_, _, c, a, *_) in enumerate(found): m.spin([P[j] for j in np.flatnonzero(own == t)], c * [1, 0, 1], a, next((np.array(d) for q, d in ASIDE.items() if np.hypot(*(c[[0, 2]] - q)) < .2), 0)) if a else 0
    return n


# ---- Whatever is still seen from a side that is not drawn: a pot, a dish, a frame. It gets that side.
def seen(m, place):
    faces, who = m.soup(*BOTH, 'hill'); s = m.trace('see', faces, place.eyes().astype('<f4'), [('face', '<i4'), ('eye', '<i4'), ('far', '<f4')]); eyes = np.zeros(len(faces), int); one = np.unique(s['face'].astype(np.int64) * 100000 + s['eye'] // 1); f, n = np.unique(one // 100000, return_counts=True); eyes[f] = n; return faces, who, eyes


def backs(m, place, check):
    names = list(m.parts); total = 0
    for _ in range(1 if check else 5):
        m.settle(); names = list(m.parts); faces, who, eyes = seen(m, place); bad = np.flatnonzero(eyes > 1); kinds = np.array([names[k].split('.')[0] for k, _ in who[bad]]); at = faces[bad, :9].reshape(-1, 3, 3).mean(1)
        lining = np.array([k == 'plaster' and any(q[1] < h['top'] and depth(h['p'], q[[0, 2]]) < -.03 for h in place.houses) for k, q in zip(kinds, at)], bool); bad, kinds = bad[~lining], kinds[~lining]  # round a window it stands 1 cm out of the wall, and its back is in the wall
        mend = np.isin(kinds, ('prop', 'plain', 'metal', 'wood', 'bark', 'plaster', 'glass', 'ashlar', 'tiles'))
        if check:
            for k in np.unique(kinds): q = bad[kinds == k]; w = q[np.argmax(eyes[q])]; print(f'  {k}: {len(q)} faces, the worst at {faces[w, :9].reshape(3, 3).mean(0).round(1)}, from {eyes[w]} places')
            return len(bad)
        if not mend.any(): break
        for k in np.unique(who[bad[mend], 0]): m.twin(names[k], who[bad[mend]][who[bad[mend], 0] == k, 1])
        total += mend.sum()
    return total


# ---- What costs and is never seen: ground under houses, walls and eaves that run on inside of the next house, the far sides of far houses, and domes on
# the horizon with more faces than dots on the screen. Small things stay whole, other tools know them by their faces, and nothing goes that may throw a shadow.
def spare(m, place):
    n = 0; melt = {}; m.settle(); front = lambda p: np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    for name, f, q, lo, hi, _ in parts(m, 'metal', 'plain'):  # a dome a mile away: its points melt into those a dot or two apart
        away = far((lo + hi) / 2) - EYES[0]; t = q.reshape(-1, 3, 3)
        if away < 300 or len(f) < 60 or np.median(np.linalg.norm(t - np.roll(t, 1, 1), axis=2)) > away * .0007: continue
        v, i = m.parts[name]; ix = i[f].reshape(-1); cell, first, of, c = np.unique(np.round(v['p'][ix] / (away * .001)).astype(int), axis=0, return_index=True, return_inverse=True, return_counts=True); of = of.reshape(-1); w = v[ix[first]].copy(); at, no = np.zeros((2, len(c), 3)); np.add.at(at, of, v['p'][ix]); np.add.at(no, of, v['n'][ix, :3])
        w['p'] = at / c[:, None]; w['n'][:, :3] = np.round(unit(no) * 127); of = of.reshape(-1, 3); of = of[(of[:, 0] != of[:, 1]) & (of[:, 1] != of[:, 2]) & (of[:, 0] != of[:, 2])]; n += len(f) - len(of); melt.setdefault(name, []).append((f, w, of))
    for name, lot in melt.items():
        v, i = m.parts[name]; q = np.ones(len(i), bool); q[np.concatenate([f for f, _, _ in lot])] = False; i = [i[q]]
        for _, w, of in lot: i.append((of + len(v)).astype('<u4')); v = np.concatenate([v, w])
        m.parts[name] = [v, np.concatenate(i)]
    for name, (v, i) in m.parts.items():  # turned away from every place an eye can be
        if name.split('.')[0] in BOTH: continue
        p = v['p'][i].astype(float); w = front(p); q = (far(p.mean(1)) > 130) & (np.hypot(w[:, 0], w[:, 2]) * EYES[0] + np.maximum(w[:, 1] * EYES[1], w[:, 1] * EYES[2]) < (w * p[:, 0]).sum(1) - 1e-3 * np.linalg.norm(w, axis=1)); n += q.sum(); m.drop(name, q, False)
    while True:  # what no open air reaches. Walls, wood and tiles also have to lie in one house, all of them, and look into it
        faces, who = m.soup(*BOTH, 'hill'); names = list(m.parts); kind = np.array([k.split('.')[0] for k in names])[who[:, 0]]; p = faces[:, :9].reshape(-1, 3, 3).astype(float); close = far(p.mean(1)) < 76
        ask = close & (kind == 'ground'); some = np.flatnonzero(close & np.isin(kind, ('wall', 'wood', 'tiles'))); p = p[some]; lo, hi = p.min(1), p.max(1); into = p * .9 + p.mean(1, keepdims=True) * .1 + unit(front(p))[:, None] * .03
        for h in place.houses:
            (x0, z0), (x1, z1) = h['p'].min(0) - .02, h['p'].max(0) + .02; c = np.flatnonzero((lo[:, 0] > x0) & (lo[:, 2] > z0) & (hi[:, 0] < x1) & (hi[:, 2] < z1) & (hi[:, 1] < h['top']))
            ask[some[c]] |= ((depth(h['p'], p[c][:, :, [0, 2]]) < .02) & (depth(h['p'], into[c][:, :, [0, 2]]) < 0)).all(1)
        ask = np.flatnonzero(ask).astype('<i4'); hid = who[ask[m.trace('hidden', faces, ask, 'i1') > 0]]; n += len(hid)
        if not len(hid): break
        for k in np.unique(hid[:, 0]): q = np.zeros(len(m.parts[names[k]][1]), bool); q[hid[hid[:, 0] == k, 1]] = True; m.drop(names[k], q, False)
    return n


REPAIRS = [('low walls without closed stones on top', copings), ('sides of houses left out', walls), ('roofs with nothing under their eaves', eaves), ('lines with boards for washing', washing), ('things that lost their legs and pipes', whole), ('heaters and dishes that look the wrong way', looks), ('faces seen from a side that is not drawn', backs)]

if __name__ == '__main__':
    data = sys.argv[1]; check = '--check' in sys.argv; place = Place(data + '/Nahlaot.json'); m = Mesh(data + '/Places/roaming.mesh'); left = 0
    for what, repair in REPAIRS:
        n = repair(m, place, check); left += n
        if n: print(f"{'left' if check else 'mended'}: {n} {what}")
    if check: print('mesh NOT whole' if left else 'mesh whole'); sys.exit(left > 0)
    n = spare(m, place)
    if n: print(f'taken out: {n} faces that nobody can see')
    if left or n: m.finish()
    else: print('nothing to mend')
