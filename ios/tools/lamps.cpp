// lamps.cpp : what the lamps of the roaming give after dark, worked out ahead. lamps.py writes what this reads and packs what it writes.
//   lamps faces.bin lamps.txt houses.txt out.bin
// For every 24 cm of the ground: the light of the warm lamps and of the white ones, with the shadows of all that stands between, and the two lamps
// that give most to a wall or a thing there. `emit` and `near` are the same as in Surfaces.metal (oneLamp).
#include "trace.h"
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <sstream>
#include <string>
#include <thread>
using namespace std;
struct Lamp { V3 p; int kind; float power, reach; };
static float ease(float a, float b, float x) { float t = min(1.f, max(0.f, (x - a) / (b - a))); return t * t * (3 - 2 * t); }
// kind 2 is a flat street lamp: nothing upwards, most of it well to the sides. The others are lanterns under a cap of iron
static float emit(int kind, float up) { return kind == 2 ? ease(.06f, .45f, up) * (1 - .4f * ease(.5f, 1, up)) : 1 - ease(.45f, .85f, -up); }
static float near(float q, float reach) { float k = q / (reach * reach), w = max(0.f, 1 - k * k); return w * w; }
int main(int, char **av) {
  ifstream f(av[1], ios::binary); int32_t n; f.read((char *)&n, 4); vector<float> t(n * 9); vector<char> kind(n); f.read((char *)t.data(), n * 36); f.read(kind.data(), n);
  vector<Lamp> lamps; { ifstream l(av[2]); Lamp a; while (l >> a.p.x >> a.p.y >> a.p.z >> a.kind >> a.power >> a.reach) lamps.push_back(a); }
  vector<vector<V3>> houses; { ifstream h(av[3]); string line; while (getline(h, line)) { istringstream s(line); V3 p{0, 0, 0}; houses.push_back({}); while (s >> p.x >> p.z) houses.back().push_back(p); } }
  Tracer ground, walls, all; // kind 0 the ground, 1 what a house is made of, 2 what stands about
  for (int i = 0; i < n; i++) { const float *a = &t[i * 9]; V3 A{a[0], a[1], a[2]}, B{a[3], a[4], a[5]}, C{a[6], a[7], a[8]}; if (kind[i] == 0) ground.add(A, B, C, i); if (kind[i] < 2) walls.add(A, B, C, i); all.add(A, B, C, i); }
  ground.build(); walls.build(); all.build();
  auto hit = [](const Hit &) { return 2; }; auto first = [](const Hit &) { return 1; };
  auto free = [&](const Tracer &T, V3 from, V3 to, float stop) { V3 d = to - from; float l = sqrt(dot(d, d)); Hit h; return l <= stop || !T.walk(from, d * (1 / l), l - stop, h, hit); };
  auto inside = [&](V3 p) { for (auto &h : houses) { bool in = false; for (size_t i = 0, j = h.size() - 1; i < h.size(); j = i++) if ((h[i].z > p.z) != (h[j].z > p.z) && p.x < (h[j].x - h[i].x) * (p.z - h[i].z) / (h[j].z - h[i].z) + h[i].x) in = !in; if (in) return true; } return false; };
  const int N = 512; const float W = 62; vector<float> light(N * N * 2); vector<uint8_t> pair(N * N * 2); vector<thread> th;
  for (int c = 0; c < 4; c++) th.emplace_back([&, c] { for (int j = c; j < N; j += 4) for (int i = 0; i < N; i++) {
    V3 p{(i + .5f) / N * 2 * W - W, 60, (j + .5f) / N * 2 * W - W}; Hit h; if (!ground.walk(p, {0, -1, 0}, 200, h, first)) continue; p.y -= h.t;
    { V3 over = p; over.y += .3f; if (all.walk(over, {0, -1, 0}, .3f, h, first)) p.y = over.y - h.t; }          // a pitch or a step lies over the ground
    unsigned dice = unsigned(j * N + i) * 2654435761u; auto roll = [&] { dice ^= dice << 13; dice ^= dice >> 17; dice ^= dice << 5; return (dice >> 8) / 16777216.f - .5f; };
    const bool in = inside(p);
    if (!in) for (auto &l : lamps) { V3 d = l.p - p; float q = dot(d, d); if (q > l.reach * l.reach) continue; const int RAYS = 24; int seen = 0;
      for (int k = 0; k < RAYS; k++) { float wide = l.kind == 2 ? .24f : .14f; seen += free(all, p + V3{roll() * .25f, .03f, roll() * .25f}, l.p + V3{roll() * wide, 0, roll() * wide}, .02f); }
      float r = sqrt(q); light[(j * N + i) * 2 + (l.kind == 2 || l.kind == 4)] += l.power * emit(l.kind, d.y / r) * near(q, l.reach) * max(0.f, d.y / r) / max(q, .12f) * seen / RAYS; }
    // the nearest wall: what is asked for so close to it is the wall itself, and from inside of a house it is asked a little before its wall
    float best = .75f; V3 face{0, 0, 0}, at = p; for (auto &w : houses) for (size_t a = 0; a < w.size(); a++) { V3 A = w[a], B = w[(a + 1) % w.size()], e = B - A; e.y = 0; V3 o{p.x - A.x, 0, p.z - A.z}; float k = min(1.f, max(0.f, dot(o, e) / max(dot(e, e), 1e-6f))); V3 m = o - e * k; float d = sqrt(dot(m, m));
      if (d < best && d > 1e-4f) { best = d; face = m * ((in ? -1 : 1) / d); at = {A.x + e.x * k, p.y, A.z + e.z * k}; } }
    const bool wall = best < .75f; if (in && !wall) continue; const V3 on = wall ? at : p, along{face.z, 0, -face.x}; if (wall) at = at + face * .25f; if (wall && in && inside(at)) continue; if (!in && !wall) at = p;
    // asked from three places along the wall: the stone over an arch must not hide the lantern above it from a strip of the door
    auto sees = [&](V3 m, V3 to) { for (float k : {0.f, -.3f, .3f}) if (free(walls, m + along * k, to, .12f)) return true; return false; };
    float top[2] = {0, 0}; int who[2] = {0, 0};
    for (size_t k = 0; k < lamps.size(); k++) { auto &l = lamps[k]; float s = 0; for (float up : {.6f, 1.5f, 2.5f, 3.6f}) { V3 m = at, d = l.p - on; m.y += up; d.y -= up; float q = dot(d, d); if (q > l.reach * l.reach) continue; float r = sqrt(q), lean = wall ? max(0.f, dot(d, face) / r) + .06f : .5f;
        float e = l.power * emit(l.kind, d.y / r) * near(q, l.reach) * lean / max(q, .3f); if (e > 1e-4f && sees(m, l.p)) s += e; }
      if (s > top[0]) { top[1] = top[0], who[1] = who[0], top[0] = s, who[0] = int(k) + 1; } else if (s > top[1]) top[1] = s, who[1] = int(k) + 1; }
    if (top[0] > 2e-3f) { pair[(j * N + i) * 2] = uint8_t(who[0]); if (top[1] > top[0] * .02f) pair[(j * N + i) * 2 + 1] = uint8_t(who[1]); }
  } });
  for (auto &x : th) x.join();
  ofstream o(av[4], ios::binary); o.write((char *)light.data(), light.size() * 4); o.write((char *)pair.data(), pair.size());
}
