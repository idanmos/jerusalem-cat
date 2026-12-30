// city.cpp : the light of the small city (city.py). Sun, sky and what the walls give back, at every point of its houses and every dot of its land.
#include "trace.h"
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <random>
#include <string>
#include <thread>
#include <unordered_map>
using namespace std;
#pragma pack(push, 1)
struct Out { float p[3]; int8_t n[4], t[4], b[4]; float uv[2]; uint8_t c[4]; float e[2]; }; // as in bake.cpp
#pragma pack(pop)
template <class A> static vector<A> all_of(string name) { ifstream f(name, ios::binary | ios::ate); vector<A> v((size_t)f.tellg() / sizeof(A)); f.seekg(0); f.read((char *)v.data(), v.size() * sizeof(A)); return v; }
int main(int, char **a) {
  const string dir = string(a[1]) + "/"; const float X0 = atof(a[2]), Z0 = atof(a[3]), CELL = atof(a[4]); const int nx = atoi(a[5]), nz = atoi(a[6]), W = atoi(a[7]), H = atoi(a[8]); const float K = atof(a[9]), UP = atof(a[10]), BASE = atof(a[11]);
  struct P { V3 p, n, c, seen; }; auto soup = all_of<P>(dir + "soup.bin"); auto land = all_of<float>(dir + "land.bin"); auto paint = all_of<V3>(dir + "paint.bin");
  const V3 sun = unit(V3{-.573f, .454f, .683f}), SUN{1.655f, 1.12f, .60f}, SKY{.42f, .47f, .55f};
  auto put = [&](V3 p) { return V3{p.x * K, (p.y - BASE) * K * UP, p.z * K}; };
  auto spot = [&](int i, int j) { return put({X0 + i * CELL, land[j * nx + i], Z0 + j * CELL}); };
  Tracer T; T.closest = 1e-3f; vector<V3> color; for (size_t i = 0; i < soup.size(); i += 3) T.add(put(soup[i].p), put(soup[i + 1].p), put(soup[i + 2].p), (int)color.size()), color.push_back(soup[i].c);
  for (int j = 0; j + 1 < nz; j++) for (int i = 0; i + 1 < nx; i++) { V3 A = spot(i, j), B = spot(i + 1, j), C = spot(i + 1, j + 1), D = spot(i, j + 1); T.add(A, C, B, (int)color.size()), color.push_back({.35f, .31f, .22f}); T.add(A, D, C, (int)color.size()), color.push_back({.35f, .31f, .22f}); }
  T.build();
  auto any = [](const Hit &) { return 2; }; auto next = [](const Hit &) { return 1; };
  auto light = [&](V3 p, V3 n, int rays, int suns, unsigned seed) { // what a white surface gives back here
    minstd_rand g(seed * 7919 + 13); uniform_real_distribution<float> R(0, 1); Hit h; float d = max(0.f, dot(n, sun)), lit = 0;
    if (d > 0) for (int i = 0; i < suns; i++) { V3 s = unit(sun + V3{R(g) - .5f, R(g) - .5f, R(g) - .5f} * .03f); lit += !T.walk(p, s, 60, h, any); }
    V3 E = SUN * (d * lit / suns), t = unit(fabs(n.y) < .9f ? cross(n, {0, 1, 0}) : cross(n, {1, 0, 0})), b = cross(n, t); float turn = R(g);
    for (int i = 0; i < rays; i++) {
      float w = 6.28318f * (i * .618034f + turn), r = sqrt((i + .5f) / rays), z = sqrt(max(0.f, 1 - r * r)); V3 v = t * (r * cos(w)) + b * (r * sin(w)) + n * z;
      if (!T.walk(p, v, 12, h, next)) { if (v.y > -.05f) E = E + SKY * (1.f / rays); continue; }
      E = E + color[h.tri] * (SUN * .38f + SKY * .4f) * (.55f / rays); // half of what is around stands in the sun
    }
    return E;
  };
  const int CPUS = max(1u, thread::hardware_concurrency()); auto spread = [&](size_t n, auto one) { vector<thread> th; for (int c = 0; c < CPUS; c++) th.emplace_back([&, c] { for (size_t i = c; i < n; i += CPUS) one(i); }); for (auto &t : th) t.join(); };
  auto rim = [&](V3 p) { float x = p.x / K, z = p.z / K, d = min(min(x - X0, X0 + (nx - 1) * CELL - x), min(z - Z0, Z0 + (nz - 1) * CELL - z)); d = min(1.f, max(0.f, (d - 40) / 520)); return d * d * (3 - 2 * d); }; // the city comes out of the haze at its edges
  auto byte = [](float x) { return (uint8_t)lround(255 * min(1.f, max(0.f, x))); }; const float TOP = 2.5f; // the brightest there is: Surfaces.metal has it too
  struct Mesh { string name; vector<Out> v; vector<uint32_t> i; V3 lo{1e9, 1e9, 1e9}, hi{-1e9, -1e9, -1e9}; void add(const Out &o) { lo = {min(lo.x, o.p[0]), min(lo.y, o.p[1]), min(lo.z, o.p[2])}; hi = {max(hi.x, o.p[0]), max(hi.y, o.p[1]), max(hi.z, o.p[2])}; v.push_back(o); } };
  // houses and trees, in squares of 16 units so that what is not looked at is not drawn
  vector<Out> pts(soup.size()); spread(soup.size(), [&](size_t i) {
    const P &s = soup[i]; V3 p = put(s.p), l = light(put(s.seen), unit(s.n), 48, 4, unsigned(lround(s.seen.x * 8) * 31 + lround(s.seen.y * 8) * 17 + lround(s.seen.z * 8))) * s.c; Out o{}; auto near = [](float x) { return round(x * 2048) / 2048; };
    o.p[0] = near(p.x); o.p[1] = near(p.y); o.p[2] = near(p.z); o.n[1] = 127; o.n[3] = 127; o.t[0] = 127; o.b[2] = -127; // its light is in its colour, so the way it faces is no matter
   
    o.c[0] = byte(sqrt(l.x / TOP)); o.c[1] = byte(sqrt(l.y / TOP)); o.c[2] = byte(sqrt(l.z / TOP)); o.c[3] = byte(rim(p)); pts[i] = o; });
  vector<Mesh> list; unordered_map<int, int> tiles; vector<unordered_map<string, uint32_t>> seen;
  for (size_t i = 0; i < pts.size(); i += 3) {
    if (!pts[i].c[3] && !pts[i + 1].c[3] && !pts[i + 2].c[3]) continue;
    int key = int((pts[i].p[0] + 100) / 16) * 100 + int((pts[i].p[2] + 100) / 16); auto t = tiles.find(key); if (t == tiles.end()) { t = tiles.emplace(key, (int)list.size()).first; list.push_back({}); list.back().name = "city.far." + to_string(key); seen.push_back({}); }
    Mesh &m = list[t->second]; V3 A{pts[i].p[0], pts[i].p[1], pts[i].p[2]}, B{pts[i + 1].p[0], pts[i + 1].p[1], pts[i + 1].p[2]}, C{pts[i + 2].p[0], pts[i + 2].p[1], pts[i + 2].p[2]}; bool back = dot(cross(B - A, C - A), soup[i].n + soup[i + 1].n + soup[i + 2].n) < 0;
    for (int k : {0, back ? 2 : 1, back ? 1 : 2}) { const Out &o = pts[i + k]; string id((const char *)&o, sizeof o); auto at = seen[t->second].find(id); if (at == seen[t->second].end()) { at = seen[t->second].emplace(id, (uint32_t)m.v.size()).first; m.add(o); } m.i.push_back(at->second); }
  }
  Mesh ground; ground.name = "city.far.land";
  for (int j = 0; j < nz; j++) for (int i = 0; i < nx; i++) { V3 p = spot(i, j); Out o{}; o.p[0] = p.x; o.p[1] = p.y; o.p[2] = p.z; o.n[1] = 127; o.n[3] = 127; o.t[0] = 127; o.b[2] = -127; o.uv[0] = i / (nx - 1.f); o.uv[1] = j / (nz - 1.f); o.c[3] = byte(rim(p)); o.e[0] = 1; ground.add(o); }
  for (int j = 0; j + 1 < nz; j++) for (int i = 0; i + 1 < nx; i++) { uint32_t A = j * nx + i; for (uint32_t q : {A, A + nx + 1, A + 1, A, A + nx, A + nx + 1}) ground.i.push_back(q); }
  { // and below it nothing but haze, far past its edges, for a screen that is wider than the city
    float low = ground.lo.y - .2f; uint32_t at = (uint32_t)ground.v.size(); for (int k = 0; k < 4; k++) { Out o = ground.v[0]; o.p[0] = k & 1 ? 400.f : -400.f; o.p[1] = low; o.p[2] = k & 2 ? 400.f : -400.f; o.c[3] = 0; ground.add(o); }
    for (uint32_t q : {0, 2, 1, 1, 2, 3}) ground.i.push_back(at + q);
  }
  list.push_back(move(ground));
  // the land, dot by dot
  vector<uint8_t> px(W * (size_t)H * 3); auto srgb = [](float x) { x = min(1.f, max(0.f, x)); return x < .0031308f ? x * 12.92f : 1.055f * pow(x, 1 / 2.4f) - .055f; };
  spread(H, [&](size_t j) { for (int i = 0; i < W; i++) {
    float u = (i + .5f) / W * (nx - 1), v = (j + .5f) / H * (nz - 1); int x = min(nx - 2, (int)u), z = min(nz - 2, (int)v); float s = u - x, t = v - z; V3 A = spot(x, z), B = spot(x + 1, z), C = spot(x + 1, z + 1), D = spot(x, z + 1);
    V3 p = s > t ? A + (B - A) * s + (C - B) * t : A + (C - D) * s + (D - A) * t, n = unit(s > t ? cross(C - B, B - A) : cross(D - A, C - D)); if (n.y < 0) n = n * -1; p = p + V3{0, .008f, 0}; uint8_t *o = &px[(j * W + i) * 3]; if (rim(p) <= 0) continue;
    V3 l = light(p, n, 24, 4, unsigned(j * W + i)) * paint[j * W + i]; o[0] = byte(srgb(l.x / TOP)); o[1] = byte(srgb(l.y / TOP)); o[2] = byte(srgb(l.z / TOP)); } });
  { ofstream o(dir + "city.ppm", ios::binary); o << "P6\n" << W << " " << H << "\n255\n"; o.write((char *)px.data(), px.size()); }
  ofstream o(dir + "city.mesh", ios::binary); auto w = [&](const void *p, size_t n) { o.write((const char *)p, n); }; uint32_t n = (uint32_t)list.size(), v = 0, x = 0; w("CAT1", 4); w(&n, 4);
  for (auto &m : list) { char nm[24] = {}; strncpy(nm, m.name.c_str(), 23); uint32_t q[4] = {v, (uint32_t)m.v.size(), x, (uint32_t)m.i.size()}; w(nm, 24); w(q, 16); w(&m.lo, 12); w(&m.hi, 12); v += q[1]; x += q[3]; }
  for (auto &m : list) w(m.v.data(), m.v.size() * sizeof(Out)); for (auto &m : list) w(m.i.data(), m.i.size() * 4);
  printf("%u meshes, %u points, %u triangles\n", n, v, x / 3);
}
