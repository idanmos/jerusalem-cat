// bake.cpp : raw triangles (export.js) -> what the app loads. Joins equal points, cuts large faces, and works out for every point
// how much of the sky it sees and how much light comes back to it from the sunlit walls around. That light never moves, so a phone need not work it out.
//   g++ -O3 -march=native -std=c++17 -pthread bake.cpp -o bake && ./bake raw.bin raw.parts out_folder
// raw.parts is text: centre x, height, centre z; sun x y z; then a line for each part: name, first byte, points
#include "trace.h"
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <map>
#include <random>
#include <string>
#include <thread>
#include <unordered_map>
using namespace std;
struct P { V3 p, n; float u, v; V3 c; float a[3]; };
struct Part { string name; int kind; vector<P> t; };
// the mean colour of each picture, and how its v runs (1: up, as in WebGL; the app's pictures run down)
struct Kind { const char *name; float albedo; int flip; };
static const Kind KINDS[] = {{"wall", .52f, 1}, {"facade", .45f, 1}, {"roof", .55f, 0}, {"tiles", .2f, 0}, {"ashlar", .5f, 1}, {"plaster", .6f, 1}, {"leaf", .1f, 1}, {"plain", 1, 1}, {"prop", .3f, 0}, {"ground", .28f, 1}, {"hill", .3f, 1}, {"glass", .05f, 1}, {"metal", .5f, 1}, {"wood", .4f, 1}, {"bark", .3f, 1}};
#pragma pack(push, 1)
struct Out { float p[3]; int8_t n[4], t[4]; float uv[2]; uint8_t c[4]; float e[2]; }; // 40 bytes
#pragma pack(pop)
static_assert(sizeof(Out) == 40);
int main(int, char **av) {
  const bool QUICK = getenv("QUICK"); // a rough light, in seconds, to look at
  ifstream f(av[1], ios::binary); vector<float> raw; f.seekg(0, ios::end); raw.resize((size_t)f.tellg() / 4); f.seekg(0); f.read((char *)raw.data(), raw.size() * 4);
  ifstream q(av[2]); V3 C, sun; q >> C.x >> C.y >> C.z >> sun.x >> sun.y >> sun.z; sun = unit(sun);
  vector<Part> parts; string name; size_t at, count;
  while (q >> name >> at >> count) {
    int k = 0; while (name != KINDS[k].name) k++;
    Part w{name, k, {}}; w.t.resize(count); const float *s = &raw[at / 4];
    for (auto &p : w.t) { p = {V3{s[0], s[1], s[2]} - C, {s[3], s[4], s[5]}, s[6], s[7], {s[8], s[9], s[10]}, {s[11], s[12], s[13]}}; s += 14; }
    parts.push_back(move(w));
  }
  auto dist = [](V3 p) { return hypot(p.x, p.z); };
  // large faces close by are cut, so that the light can change along them. An edge is cut by its length alone, so neighbours agree
  auto mix = [](const P &a, const P &b) { P m = a; m.p = (a.p + b.p) * .5f; m.n = unit(a.n + b.n); m.u = (a.u + b.u) / 2; m.v = (a.v + b.v) / 2; m.c = (a.c + b.c) * .5f; return m; };
  for (auto &w : parts) {
    if (w.name != "wall" && w.name != "roof" && w.name != "ashlar" && w.name != "tiles") continue;
    vector<P> todo = move(w.t), done;
    while (!todo.empty()) {
      P t[3] = {todo.end()[-3], todo.end()[-2], todo.end()[-1]}; todo.resize(todo.size() - 3);
      int e = -1; float L = 1.7f;
      for (int i = 0; i < 3; i++) { V3 d = t[(i + 1) % 3].p - t[i].p; float l = sqrt(dot(d, d)); float m = dist((t[i].p + t[(i + 1) % 3].p) * .5f); if (m < 52 && l > L + 1e-3f) L = l, e = i; }
      if (e < 0) { done.insert(done.end(), t, t + 3); continue; }
      const P a = t[e], b = t[(e + 1) % 3], c = t[(e + 2) % 3], m = mix(a, b); for (const P &x : {a, m, c, m, b, c}) todo.push_back(x);
    }
    w.t = move(done);
  }
  // light
  Tracer T; vector<pair<int, V3>> face; // what a ray meets: its colour
  vector<V3> normal;
  for (auto &w : parts) { if (w.name == "leaf" || w.name == "hill") continue; for (size_t i = 0; i < w.t.size(); i += 3) { if (dist(w.t[i].p) > 105) continue; T.add(w.t[i].p, w.t[i + 1].p, w.t[i + 2].p, (int)normal.size()); normal.push_back(unit(cross(w.t[i + 1].p - w.t[i].p, w.t[i + 2].p - w.t[i].p))); face.push_back({w.kind, w.t[i].c * KINDS[w.kind].albedo}); } }
  T.build(); printf("%zu triangles meet the light\n", face.size());
  const V3 SUN{1.655f, 1.12f, .60f}, SKY{.42f, .47f, .55f}; // the same strengths as in the web game
  auto all = [](const Hit &) { return 1; }; auto first = [](const Hit &) { return 2; };
  auto light = [&](V3 p, V3 n, int rays, unsigned seed, float &sky, V3 &back) {
    mt19937 g(seed); uniform_real_distribution<float> R(0, 1);
    V3 t = unit(fabs(n.y) < .9f ? cross(n, {0, 1, 0}) : cross(n, {1, 0, 0})), b = cross(n, t); sky = 0; back = {0, 0, 0}; V3 o = p + n * .012f; float turn = R(g);
    for (int i = 0; i < rays; i++) {
      float a = 6.28318f * (i * .618034f + turn), r = sqrt((i + .5f) / rays), z = sqrt(max(0.f, 1 - r * r)); V3 d = t * (r * cos(a)) + b * (r * sin(a)) + n * z; Hit h;
      if (!T.walk(o, d, 90, h, all)) { sky += d.y > -.05f ? 1 : 0; continue; }
      V3 m = normal[h.tri]; if (dot(m, d) > 0) m = m * -1; V3 e = o + d * h.t + m * .01f; float c = dot(m, sun); Hit s; V3 E = SKY * .45f;
      if (c > 0 && !T.walk(e, sun, 120, s, first)) E = E + SUN * c;
      back = back + E * face[h.tri].second;
    }
    sky /= rays; back = back * (1.f / rays);
  };
  // join equal points, one mesh for each kind, ring (close, far) and quarter
  struct Mesh { string name; int kind; vector<Out> v; vector<uint32_t> i; V3 lo{1e9, 1e9, 1e9}, hi{-1e9, -1e9, -1e9}; };
  map<string, Mesh> meshes; map<string, unordered_map<string, uint32_t>> seen;
  auto byte = [](float x) { return (uint8_t)lround(255 * min(1.f, max(0.f, x))); }; auto sb = [](float x) { return (int8_t)lround(127 * min(1.f, max(-1.f, x))); };
  for (auto &w : parts) for (size_t i = 0; i < w.t.size(); i += 3) {
    const P *t = &w.t[i]; V3 m = (t[0].p + t[1].p + t[2].p) * (1 / 3.f); bool far = dist(m) > 60;
    if (dot(cross(t[1].p - t[0].p, t[2].p - t[0].p), t[0].n + t[1].n + t[2].n) < 0) swap(w.t[i + 1], w.t[i + 2]); // every face looks the way its points say
    V3 e = t[1].p - t[0].p, g = t[2].p - t[0].p; if (dot(cross(e, g), cross(e, g)) < 1e-14f) continue;
    float a = t[1].u - t[0].u, b = t[1].v - t[0].v, c = t[2].u - t[0].u, d = t[2].v - t[0].v, D = a * d - b * c; V3 tu = fabs(D) > 1e-12f ? (e * d - g * b) * (1 / D) : cross({0, 1, 0}, t[0].n), tv = fabs(D) > 1e-12f ? (g * a - e * c) * (1 / D) : V3{0, 1, 0};
    string key = w.name + (far ? ".far." : ".near.") + char('0' + (m.x > 0) + 2 * (m.z > 0)); Mesh &M = meshes[key]; M.name = key; M.kind = w.kind; auto &S = seen[key];
    for (int k = 0; k < 3; k++) {
      const P &p = t[k]; V3 n = p.n, x = tu - n * dot(n, tu); x = dot(x, x) > 1e-12f ? unit(x) : unit(fabs(n.y) < .9f ? cross({0, 1, 0}, n) : V3{1, 0, 0}); float hand = dot(cross(n, x), tv) < 0 ? -1 : 1;
      Out o{}; o.p[0] = p.p.x; o.p[1] = p.p.y; o.p[2] = p.p.z; o.n[0] = sb(n.x); o.n[1] = sb(n.y); o.n[2] = sb(n.z); o.n[3] = hand > 0 ? 127 : -127; o.t[0] = sb(x.x); o.t[1] = sb(x.y); o.t[2] = sb(x.z);
      o.uv[0] = p.u; o.uv[1] = KINDS[w.kind].flip ? 1 - p.v : p.v; bool f = w.name == "facade"; o.c[0] = byte(sqrt(p.c.x)); o.c[1] = byte(sqrt(p.c.y)); o.c[2] = byte(sqrt(p.c.z)); o.c[3] = f ? byte(p.a[2] / 160) : 255; if (f) o.e[0] = p.a[0], o.e[1] = p.a[1];
      string id((char *)&o, sizeof o); auto it = S.find(id); if (it == S.end()) { it = S.emplace(id, (uint32_t)M.v.size()).first; M.v.push_back(o); M.lo = {min(M.lo.x, p.p.x), min(M.lo.y, p.p.y), min(M.lo.z, p.p.z)}; M.hi = {max(M.hi.x, p.p.x), max(M.hi.y, p.p.y), max(M.hi.z, p.p.z)}; }
      M.i.push_back(it->second);
    }
  }
  vector<Mesh *> list; for (auto &m : meshes) list.push_back(&m.second);
  const int CPUS = max(1u, thread::hardware_concurrency()); auto spread = [&](size_t n, auto work) { vector<thread> th; for (int c = 0; c < CPUS; c++) th.emplace_back([&, c] { for (size_t i = c; i < n; i += CPUS) work(i); }); for (auto &t : th) t.join(); };
  for (auto *m : list) { if (m->kind == 1 || m->kind == 10) continue; spread(m->v.size(), [&](size_t i) { Out &o = m->v[i]; V3 p{o.p[0], o.p[1], o.p[2]}; float far = dist(p); if (far > 90) return; float s; V3 b; light(p, unit(V3{o.n[0] / 127.f, o.n[1] / 127.f, o.n[2] / 127.f}), QUICK ? 24 : far < 55 ? 128 : 32, i * 7 + 1, s, b); if (m->kind == 6) s = max(s, .35f); o.c[3] = byte(s); o.e[0] = (b.x * .3f + b.y * .59f + b.z * .11f); }); }
  string dir = av[3]; dir += "/";
  // the ground gets its light from a picture: 124 metres, 768 points
  { const int N = QUICK ? 256 : 768; const float W = 62; vector<uint8_t> px(N * N * 3); vector<float> y(N * N, 1e9f); Tracer G; int n = 0; for (auto &w : parts) if (w.name == "ground") for (size_t i = 0; i < w.t.size(); i += 3) if (dist(w.t[i].p) < 140) G.add(w.t[i].p, w.t[i + 1].p, w.t[i + 2].p, n++); G.build();
    spread(N, [&](size_t j) { for (int i = 0; i < N; i++) { V3 p{(i + .5f) / N * 2 * W - W, 60, (j + .5f) / N * 2 * W - W}; Hit h; if (!G.walk(p, {0, -1, 0}, 200, h, all)) continue; p.y -= h.t; float s; V3 b; light(p, {0, 1, 0}, QUICK ? 40 : 100, unsigned(j * N + i), s, b); uint8_t *o = &px[(j * N + i) * 3]; o[0] = byte(sqrt(s)); o[1] = byte(sqrt(b.x * .3f + b.y * .59f + b.z * .11f)); } });
    ofstream o(dir + "ground_light.ppm", ios::binary); o << "P6\n" << N << " " << N << "\n255\n"; o.write((char *)px.data(), px.size()); }
  ofstream o(dir + "Nahlaot.mesh", ios::binary); auto put = [&](const void *p, size_t n) { o.write((const char *)p, n); }; uint32_t n = (uint32_t)list.size(), v = 0, x = 0; put("CAT1", 4); put(&n, 4);
  for (auto *m : list) { char nm[24] = {}; strncpy(nm, m->name.c_str(), 23); uint32_t q[4] = {v, (uint32_t)m->v.size(), x, (uint32_t)m->i.size()}; put(nm, 24); put(q, 16); put(&m->lo, 12); put(&m->hi, 12); v += q[1]; x += q[3]; }
  for (auto *m : list) put(m->v.data(), m->v.size() * sizeof(Out)); for (auto *m : list) put(m->i.data(), m->i.size() * 4);
  map<string, pair<size_t, size_t>> sum; for (auto *m : list) { auto &s = sum[KINDS[m->kind].name]; s.first += m->v.size(); s.second += m->i.size() / 3; } for (auto &s : sum) printf("%-8s %7zu points %7zu triangles\n", s.first.c_str(), s.second.first, s.second.second);
  printf("%u meshes, %u points, %u triangles, %.1f MB\n", n, v, x / 3, (v * 40. + x * 4.) / 1e6);
}
