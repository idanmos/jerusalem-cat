// bake.cpp : raw triangles (export.js) -> what the app loads. Joins equal points, cuts large faces, and works out for every point
// how much of the sky it sees and how much light comes back to it from the sunlit walls around. That light never moves, so a phone need not work it out.
//   g++ -O3 -march=native -std=c++17 -pthread bake.cpp -o bake && ./bake raw.bin raw.parts out_folder name
// raw.parts is text: centre x, height, centre z; sun x y z; how many points the way of a course has (0: a place to roam in) and then x, z, height
// of each; then a line for each part: name, first byte, points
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
static const Kind KINDS[] = {{"wall", .52f, 1}, {"facade", .45f, 1}, {"roof", .55f, 0}, {"tiles", .2f, 0}, {"ashlar", .5f, 1}, {"plaster", .6f, 1}, {"leaf", .1f, 1}, {"plain", 1, 1}, {"prop", .3f, 0}, {"ground", .28f, 1}, {"hill", .3f, 1}, {"glass", .05f, 1}, {"metal", .5f, 1}, {"wood", .4f, 1}, {"bark", .3f, 1}, {"cloth", .4f, 0}, {"sign", .4f, 0}, {"water", .05f, 1}, {"grass", .2f, 1}};
#pragma pack(push, 1)
struct Out { float p[3]; int8_t n[4], t[4], b[4]; float uv[2]; uint8_t c[4]; float e[2]; }; // 44 bytes, as World.layout in the app: they go to the GPU as they are
#pragma pack(pop)
static_assert(sizeof(Out) == 44);
int main(int, char **av) {
  const bool QUICK = getenv("QUICK"); // a rough light, in seconds, to look at
  ifstream f(av[1], ios::binary); vector<float> raw; f.seekg(0, ios::end); raw.resize((size_t)f.tellg() / 4); f.seekg(0); f.read((char *)raw.data(), raw.size() * 4);
  ifstream q(av[2]); V3 C, sun; q >> C.x >> C.y >> C.z >> sun.x >> sun.y >> sun.z; sun = unit(sun);
  int steps; q >> steps; vector<V3> way(steps); vector<float> along(steps); for (int i = 0; i < steps; i++) { V3 &p = way[i]; q >> p.x >> p.z >> p.y; p = p - C; along[i] = i ? along[i - 1] + hypot(p.x - way[i - 1].x, p.z - way[i - 1].z) : 0; }
  // how far from the way light is worked out and edges are cut; a course is long and narrow, and its cat is large
  // REACH: how far the cat may go from the middle of a place it roams in. Nahlaot alone is 46; joined
  // to the market it is more, and the light is worked out that far too, not only around the middle.
  const float reach = getenv("REACH") ? atof(getenv("REACH")) : 46;
  const bool ROAM = getenv("ROAM"); // the way is the seam of a joined roaming place, not a course
  struct Reach { float cut, piece, meets, shade, good, some; } R = steps && !ROAM ? Reach{14, 2.6f, 75, 30, 16, 60} : Reach{reach + 6, 1.7f, reach + 59, reach + 14, reach + 9, reach + 44};
  vector<Part> parts; string name; size_t at, count;
  while (q >> name >> at >> count) {
    int k = 0; while (name != KINDS[k].name) k++;
    Part w{name, k, {}}; w.t.resize(count); const float *s = &raw[at / 4];
    for (auto &p : w.t) { p = {V3{s[0], s[1], s[2]} - C, {s[3], s[4], s[5]}, s[6], s[7], {s[8], s[9], s[10]}, {s[11], s[12], s[13]}}; s += 14; }
    parts.push_back(move(w));
  }
  auto step = [&](V3 p) { int b = 0; float d = 1e18f; for (int i = 0; i < steps; i++) { float x = way[i].x - p.x, z = way[i].z - p.z, e = x * x + z * z; if (e < d) d = e, b = i; } return b; };
  auto dist = [&](V3 p) { if (!steps) return hypot(p.x, p.z); V3 w = way[step(p)]; return hypot(p.x - w.x, p.z - w.z); };
  // The app draws only the front of a face, and the browser draws both sides. What can be seen from behind, a dish or a bowl, gets its other side here: near the way.
  { Tracer S; for (auto &w : parts) if (w.name != "leaf" && w.name != "grass") for (size_t i = 0; i < w.t.size(); i += 3) S.add(w.t[i].p, w.t[i + 1].p, w.t[i + 2].p, 0); S.build();
    for (auto &w : parts) {
      if (w.name != "plain" && w.name != "metal" && w.name != "prop") continue;
      const size_t n = w.t.size(); vector<char> bare(n / 3); vector<thread> th; const int CPUS = max(1u, thread::hardware_concurrency());
      for (int c = 0; c < CPUS; c++) th.emplace_back([&, c] { for (size_t f = c; f < n / 3; f += CPUS) {
        const P *t = &w.t[f * 3]; V3 m = (t[0].p + t[1].p + t[2].p) * (1 / 3.f), b = unit(t[0].n + t[1].n + t[2].n) * -1.f, o = m + b * .004f; if (dist(m) > 45) continue;
        int out = 0; for (int k = 0; k < 14; k++) { float y = 1 - 2 * (k + .5f) / 14, r = sqrt(1 - y * y), a = k * 2.4f; V3 d = {r * cos(a), y, r * sin(a)}; if (d.y < -.25f || dot(d, b) < .2f) continue; Hit h; if (!S.walk(o, d, 5, h, [](const Hit &) { return 1; })) out++; }
        bare[f] = out > 1; } });
      for (auto &x : th) x.join();
      size_t more = 0; for (size_t f = 0; f < n / 3; f++) if (bare[f]) { more++; for (int k : {0, 2, 1}) { P p = w.t[f * 3 + k]; p.n = p.n * -1.f; w.t.push_back(p); } }
      printf("%-6s %zu faces, %zu got another side\n", w.name.c_str(), n / 3, more);
    } }
  // on a course the camera is never close, so small things are made of fewer points: those that share a small cell become one, and faces that vanish are dropped
  if (steps) for (auto &w : parts) {
    if (w.name != "plain" && w.name != "prop" && w.name != "metal") continue;
    struct Look { V3 n{0, 0, 0}, c{0, 0, 0}; int k = 0; }; unordered_map<string, Look> looks; // and points of a cell that look the same way share one normal and one colour
    vector<V3> walks; if (const char *f = getenv("STREETS")) { ifstream l(f); V3 a; while (l >> a.x >> a.z) walks.push_back(a); } // in the free roaming the cat comes close to all that stands on a street
    auto street = [&](V3 p) { float q = 1e9f; for (auto &a : walks) q = min(q, (a.x - p.x) * (a.x - p.x) + (a.z - p.z) * (a.z - p.z)); return sqrt(q); };
    struct Cell { V3 sum{0, 0, 0}; int n = 0; }; unordered_map<string, Cell> cells; vector<Cell *> of(w.t.size());
    for (size_t i = 0; i < w.t.size(); i++) { V3 p = w.t[i].p, s = way[step(p)]; float d = hypot(p.x - s.x, p.z - s.z) + max(0.f, s.y - p.y - 1) * 2, c = !walks.empty() && street(p) < 6 ? .012f : d < 6 ? .03f : d < 14 ? .07f : d < 45 ? .14f : .3f;
      long k[4] = {lround(p.x / c), lround(p.y / c), lround(p.z / c), lround(c * 1000)}; Cell &e = cells[string((char *)k, sizeof k)]; e.sum = e.sum + p; e.n++; of[i] = &e; }
    vector<P> kept; unordered_map<string, int> faces;
    for (size_t i = 0; i < w.t.size(); i += 3) { Cell *a[3] = {of[i], of[i + 1], of[i + 2]}; if (a[0] == a[1] || a[1] == a[2] || a[0] == a[2]) continue; Cell *o[3] = {a[0], a[1], a[2]}; sort(o, o + 3);
      P t[3]; for (int k = 0; k < 3; k++) t[k] = w.t[i + k], t[k].p = a[k]->sum * (1.f / a[k]->n); V3 m = t[0].n + t[1].n + t[2].n; string id((char *)o, sizeof o); id += char(m.x * .8f + 8), id += char(m.y * .8f + 8), id += char(m.z * .8f + 8); if (faces[id]++) continue;
      V3 f = cross(t[1].p - t[0].p, t[2].p - t[0].p); if (dot(f, f) < 1e-12f) continue; if (dot(f, m) < 0) swap(t[1], t[2]); kept.insert(kept.end(), t, t + 3); }
    auto look = [&](const P &p) -> Look & { long k[9] = {lround(p.p.x * 512), lround(p.p.y * 512), lround(p.p.z * 512), lround(p.n.x * 1.4f), lround(p.n.y * 1.4f), lround(p.n.z * 1.4f), lround(sqrt(p.c.x) * 8), lround(sqrt(p.c.y) * 8), lround(sqrt(p.c.z) * 8)}; return looks[string((char *)k, sizeof k)]; };
    for (auto &p : kept) { Look &l = look(p); l.n = l.n + p.n; l.c = l.c + p.c; l.k++; } vector<Look *> own(kept.size()); for (size_t i = 0; i < kept.size(); i++) own[i] = &look(kept[i]); for (size_t i = 0; i < kept.size(); i++) kept[i].n = unit(own[i]->n), kept[i].c = own[i]->c * (1.f / own[i]->k);
    printf("%-6s %zu -> %zu triangles\n", w.name.c_str(), w.t.size() / 3, kept.size() / 3); w.t = move(kept);
  }
  // large faces close by are cut, so that the light can change along them. An edge is cut by its length alone, so neighbours agree
  auto mix = [](const P &a, const P &b) { P m = a; m.p = (a.p + b.p) * .5f; m.n = unit(a.n + b.n); m.u = (a.u + b.u) / 2; m.v = (a.v + b.v) / 2; m.c = (a.c + b.c) * .5f; return m; };
  for (auto &w : parts) {
    if (w.name != "wall" && w.name != "roof" && w.name != "ashlar" && w.name != "tiles" && !(steps && w.name == "ground")) continue;
    vector<P> todo = move(w.t), done;
    while (!todo.empty()) {
      P t[3] = {todo.end()[-3], todo.end()[-2], todo.end()[-1]}; todo.resize(todo.size() - 3);
      int e = -1; float L = R.piece;
      for (int i = 0; i < 3; i++) { V3 d = t[(i + 1) % 3].p - t[i].p; float l = sqrt(dot(d, d)); float m = dist((t[i].p + t[(i + 1) % 3].p) * .5f); if ((steps ? l > R.piece + max(0.f, m - R.cut) : m < R.cut) && l > L + 1e-3f) L = l, e = i; }
      if (e < 0) { done.insert(done.end(), t, t + 3); continue; }
      const P a = t[e], b = t[(e + 1) % 3], c = t[(e + 2) % 3], m = mix(a, b); for (const P &x : {a, m, c, m, b, c}) todo.push_back(x);
    }
    w.t = move(done);
  }
  // light
  Tracer T; vector<pair<int, V3>> face; // what a ray meets: its colour
  vector<V3> normal;
  for (auto &w : parts) { if (w.name == "leaf" || w.name == "hill" || w.name == "grass") continue; for (size_t i = 0; i < w.t.size(); i += 3) { if (dist(w.t[i].p) > R.meets) continue; T.add(w.t[i].p, w.t[i + 1].p, w.t[i + 2].p, (int)normal.size()); normal.push_back(unit(cross(w.t[i + 1].p - w.t[i].p, w.t[i + 2].p - w.t[i].p))); face.push_back({w.kind, w.t[i].c * KINDS[w.kind].albedo}); } }
  T.build(); printf("%zu triangles meet the light\n", face.size());
  struct Lamp { V3 p; float power; }; vector<Lamp> lamps, lanterns; if (const char *f = getenv("LANTERNS")) { ifstream l(f); Lamp a; while (l >> a.p.x >> a.p.y >> a.p.z >> a.power) { a.p = a.p - C; lanterns.push_back(a); } printf("%zu lanterns\n", lanterns.size()); }
  if (const char *f = getenv("LAMPS")) { ifstream l(f); Lamp a; while (l >> a.p.x >> a.p.y >> a.p.z >> a.power) lamps.push_back(a); printf("%zu lamps\n", lamps.size()); }
  const float DAY = lamps.empty() ? 1 : 0; const V3 SUN = V3{1.655f, 1.12f, .60f} * DAY, SKY = V3{.42f, .47f, .55f} * (lamps.empty() ? 1.f : .03f); // the same strengths as in the web game
  auto all = [](const Hit &) { return 1; }; auto first = [](const Hit &) { return 2; };
  // what the lamps of an evening give to a place; `sharp`: with the shadows of what stands between
  auto lit = [&](V3 p, V3 n, bool sharp) { float all_ = 0; for (auto &l : lamps) { V3 d = l.p - p; float q = dot(d, d); if (q > 150) continue; float r = sqrt(q), c = dot(n, d) / max(r, .01f); if (c <= 0) continue; float e = l.power * 7 * c / (q + .35f) * (1 - q / 150); if (e < .004f) continue; Hit s; if (sharp && T.walk(p + n * .02f, d * (1 / r), r - .16f, s, first)) continue; all_ += e; } return all_; };
  // the lanterns of a place that also has a day: their light goes beside the day's, in uv1.y and in the blue of the ground's picture, and the shader turns it up at dusk.
  // A part of it comes round corners, from the stones it falls on
  auto lanternLight = [&](V3 p, V3 n) { float e = 0; for (auto &l : lanterns) { V3 d = l.p - p; float q = dot(d, d); if (q > 190) continue; float r = sqrt(q), c = dot(n, d) / max(r, .01f), k = l.power * 7 / (q + .6f) * (1 - q / 190); if (k < .004f) continue; e += k * .10f; if (c <= 0) continue; Hit s; if (r > .3f && T.walk(p + n * .02f, d * (1 / r), r - .24f, s, first)) continue; e += k * c; } return min(e, 4.f); };
  auto light = [&](V3 p, V3 n, int rays, unsigned seed, float &sky, V3 &back) {
    mt19937 g(seed); uniform_real_distribution<float> R(0, 1);
    V3 t = unit(fabs(n.y) < .9f ? cross(n, {0, 1, 0}) : cross(n, {1, 0, 0})), b = cross(n, t); sky = 0; back = {0, 0, 0}; V3 o = p + n * .012f; float turn = R(g);
    for (int i = 0; i < rays; i++) {
      float a = 6.28318f * (i * .618034f + turn), r = sqrt((i + .5f) / rays), z = sqrt(max(0.f, 1 - r * r)); V3 d = t * (r * cos(a)) + b * (r * sin(a)) + n * z; Hit h;
      if (!T.walk(o, d, 90, h, all)) { sky += d.y > -.05f ? 1 : 0; continue; }
      V3 m = normal[h.tri]; if (dot(m, d) > 0) m = m * -1; V3 e = o + d * h.t + m * .01f; float c = dot(m, sun); Hit s; V3 E = SKY * .45f;
      if (DAY > 0 && c > 0 && !T.walk(e, sun, 120, s, first)) E = E + SUN * c;
      if (!lamps.empty()) E = E + V3{1.f, .8f, .55f} * (min(2.f, lit(e, m, false)) * .55f);
      back = back + E * face[h.tri].second;
    }
    sky /= rays; back = back * (1.f / rays);
    if (!lamps.empty()) { float e = lit(p, n, true); back = back + V3{e, e, e} * .42f; }
  };
  // join equal points, one mesh for each kind, ring (close, far) and quarter
  struct Mesh { string name; int kind; vector<Out> v; vector<uint32_t> i; V3 lo{1e9, 1e9, 1e9}, hi{-1e9, -1e9, -1e9}; };
  map<string, Mesh> meshes; map<string, unordered_map<string, uint32_t>> seen;
  auto byte = [](float x) { return (uint8_t)lround(255 * min(1.f, max(0.f, x))); }; auto sb = [](float x) { return (int8_t)lround(127 * min(1.f, max(-1.f, x))); };
  // what has no picture of bumps needs no direction for it, and what has no picture at all no place on it: so more points are equal
  for (auto &w : parts) { const bool bare = w.name == "plain" || w.name == "metal" || w.name == "glass" || w.name == "hill" || w.name == "water" || w.name == "grass", smooth = bare || w.name == "prop" || w.name == "leaf" || w.name == "cloth" || w.name == "sign"; for (size_t i = 0; i < w.t.size(); i += 3) {
    const P *t = &w.t[i]; V3 m = (t[0].p + t[1].p + t[2].p) * (1 / 3.f); bool far = dist(m) > R.shade;
    if (dot(cross(t[1].p - t[0].p, t[2].p - t[0].p), t[0].n + t[1].n + t[2].n) < 0) swap(w.t[i + 1], w.t[i + 2]); // every face looks the way its points say
    V3 e = t[1].p - t[0].p, g = t[2].p - t[0].p; if (dot(cross(e, g), cross(e, g)) < 1e-14f) continue;
    float a = t[1].u - t[0].u, b = t[1].v - t[0].v, c = t[2].u - t[0].u, d = t[2].v - t[0].v, D = a * d - b * c; V3 tu = fabs(D) > 1e-12f ? (e * d - g * b) * (1 / D) : cross({0, 1, 0}, t[0].n), tv = fabs(D) > 1e-12f ? (g * a - e * c) * (1 / D) : V3{0, 1, 0};
    string key = w.name + (far ? ".far." : ".near.") + (steps ? to_string(int(along[step(m)] / (far ? 360 : 80))) : string(1, char('0' + (m.x > 0) + 2 * (m.z > 0)))); Mesh &M = meshes[key]; M.name = key; M.kind = w.kind; auto &S = seen[key];
    for (int k = 0; k < 3; k++) {
      P p = t[k]; if (steps) { auto near = [](float &x, float k) { x = round(x * k) / k; }; near(p.p.x, 1024), near(p.p.y, 1024), near(p.p.z, 1024), near(p.u, 2048), near(p.v, 2048); } // a millimetre is enough, and packs well
      if (bare) p.u = p.v = 0;
      V3 n = p.n, x = smooth ? V3{0, 0, 0} : tu - n * dot(n, tu); x = dot(x, x) > 1e-12f ? unit(x) : unit(fabs(n.y) < .9f ? cross({0, 1, 0}, n) : V3{1, 0, 0}); float hand = dot(cross(n, x), tv) < 0 ? -1 : 1;
      Out o{}; o.p[0] = p.p.x; o.p[1] = p.p.y; o.p[2] = p.p.z; o.n[0] = sb(n.x); o.n[1] = sb(n.y); o.n[2] = sb(n.z); o.n[3] = hand > 0 ? 127 : -127; o.t[0] = sb(x.x); o.t[1] = sb(x.y); o.t[2] = sb(x.z); V3 bi = cross(n, x) * hand; o.b[0] = sb(bi.x); o.b[1] = sb(bi.y); o.b[2] = sb(bi.z);
      o.uv[0] = p.u; o.uv[1] = KINDS[w.kind].flip ? 1 - p.v : p.v; bool f = w.name == "facade"; o.c[0] = byte(sqrt(p.c.x)); o.c[1] = byte(sqrt(p.c.y)); o.c[2] = byte(sqrt(p.c.z)); o.c[3] = f ? byte(p.a[2] / 160) : 255; if (f) o.e[0] = p.a[0]; o.e[1] = p.a[1]; // of a cloth: how loose it hangs
      string id((char *)&o, sizeof o); auto it = S.find(id); if (it == S.end()) { it = S.emplace(id, (uint32_t)M.v.size()).first; M.v.push_back(o); M.lo = {min(M.lo.x, p.p.x), min(M.lo.y, p.p.y), min(M.lo.z, p.p.z)}; M.hi = {max(M.hi.x, p.p.x), max(M.hi.y, p.p.y), max(M.hi.z, p.p.z)}; }
      M.i.push_back(it->second);
    }
  } }
  vector<Mesh *> list; for (auto &m : meshes) list.push_back(&m.second);
  const int CPUS = max(1u, thread::hardware_concurrency()); auto spread = [&](size_t n, auto work) { vector<thread> th; for (int c = 0; c < CPUS; c++) th.emplace_back([&, c] { for (size_t i = c; i < n; i += CPUS) work(i); }); for (auto &t : th) t.join(); };
  for (auto *m : list) { if (m->kind == 1 || m->kind == 10) continue; spread(m->v.size(), [&](size_t i) { Out &o = m->v[i]; V3 p{o.p[0], o.p[1], o.p[2]}; float far = dist(p); if (far > R.some) return; float s; V3 b; light(m->kind == 18 ? p + V3{0, .7f, 0} : p, unit(V3{o.n[0] / 127.f, o.n[1] / 127.f, o.n[2] / 127.f}), QUICK ? 24 : far < R.good ? 128 : 32, i * 7 + 1, s, b); if (m->kind == 6 || m->kind == 18) s = max(s, .35f); o.c[3] = byte(s); o.e[0] = (b.x * .3f + b.y * .59f + b.z * .11f);
    if (!lanterns.empty() && m->kind != 6 && m->kind != 9 && m->kind != 11 && !(KINDS[m->kind].name == string("grass"))) { float e = lanternLight(p, unit(V3{o.n[0] / 127.f, o.n[1] / 127.f, o.n[2] / 127.f})); o.e[1] = m->kind == 7 ? max(o.e[1], e * .11f) : e; } }); }
  string dir = av[3]; dir += "/";
  // the ground gets its light from a picture: 124 metres, 768 points; of a joined place its whole rectangle (FRAME: west, north, width, depth), four points to a metre
  if (!steps || ROAM) { float X0 = -62, Z0 = -62, WX = 124, WZ = 124; const char *frame = getenv("FRAME"); if (frame) sscanf(frame, "%f %f %f %f", &X0, &Z0, &WX, &WZ); const int N = frame ? int(WX) * (QUICK ? 2 : 4) : QUICK ? 256 : 768, M = frame ? int(WZ) * (QUICK ? 2 : 4) : N; vector<uint8_t> px(N * M * 3); Tracer G; int n = 0; for (auto &w : parts) if (w.name == "ground") for (size_t i = 0; i < w.t.size(); i += 3) if (frame || dist(w.t[i].p) < 140) G.add(w.t[i].p, w.t[i + 1].p, w.t[i + 2].p, n++); G.build();
    spread(M, [&](size_t j) { for (int i = 0; i < N; i++) { V3 p{X0 + (i + .5f) / N * WX, 60, Z0 + (j + .5f) / M * WZ}; Hit h; if (!G.walk(p, {0, -1, 0}, 200, h, all)) continue; p.y -= h.t; float s; V3 b; light(p, {0, 1, 0}, QUICK ? 40 : 100, unsigned(j * N + i), s, b); uint8_t *o = &px[(j * N + i) * 3]; o[0] = byte(sqrt(s)); o[1] = byte(sqrt(b.x * .3f + b.y * .59f + b.z * .11f)); o[2] = byte(sqrt(lanternLight(p, {0, 1, 0}) / 3)); } });
    ofstream o(dir + "ground_light.ppm", ios::binary); o << "P6\n" << N << " " << M << "\n255\n"; o.write((char *)px.data(), px.size()); }
  ofstream o(dir + av[4] + ".mesh", ios::binary); auto put = [&](const void *p, size_t n) { o.write((const char *)p, n); }; uint32_t n = (uint32_t)list.size(), v = 0, x = 0; put("CAT1", 4); put(&n, 4);
  for (auto *m : list) { char nm[24] = {}; strncpy(nm, m->name.c_str(), 23); uint32_t q[4] = {v, (uint32_t)m->v.size(), x, (uint32_t)m->i.size()}; put(nm, 24); put(q, 16); put(&m->lo, 12); put(&m->hi, 12); v += q[1]; x += q[3]; }
  for (auto *m : list) put(m->v.data(), m->v.size() * sizeof(Out)); for (auto *m : list) put(m->i.data(), m->i.size() * 4);
  map<string, pair<size_t, size_t>> sum; for (auto *m : list) { auto &s = sum[KINDS[m->kind].name]; s.first += m->v.size(); s.second += m->i.size() / 3; } for (auto &s : sum) printf("%-8s %7zu points %7zu triangles\n", s.first.c_str(), s.second.first, s.second.second);
  printf("%u meshes, %u points, %u triangles, %.1f MB\n", n, v, x / 3, (v * 44. + x * 4.) / 1e6);
}
