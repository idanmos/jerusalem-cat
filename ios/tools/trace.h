// A small ray tracer: triangles in a tree of boxes. Used to work out the light that never moves (bake.cpp).
#pragma once
#include <algorithm>
#include <cmath>
#include <vector>
struct V3 { float x, y, z; };
inline V3 operator+(V3 a, V3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
inline V3 operator-(V3 a, V3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
inline V3 operator*(V3 a, float k) { return {a.x * k, a.y * k, a.z * k}; }
inline V3 operator*(V3 a, V3 b) { return {a.x * b.x, a.y * b.y, a.z * b.z}; }
inline float dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
inline V3 cross(V3 a, V3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
inline V3 unit(V3 a) { float l = std::sqrt(dot(a, a)); return l > 1e-12f ? a * (1 / l) : V3{0, 1, 0}; }
inline float axis(V3 a, int k) { return k == 0 ? a.x : k == 1 ? a.y : a.z; }

struct Hit { float t, u, v; int tri; };
struct Tracer {
  struct Tri { V3 a, e, f; int id; };
  struct Node { V3 lo, hi; int first, count, right; };
  std::vector<Tri> tris; std::vector<Node> nodes;
  void add(V3 a, V3 b, V3 c, int id) { tris.push_back({a, b - a, c - a, id}); }
  void build() { nodes.clear(); nodes.reserve(tris.size() / 2 + 16); split(0, (int)tris.size()); }
  int split(int from, int to) {
    int me = (int)nodes.size(); nodes.push_back({});
    V3 lo{1e9, 1e9, 1e9}, hi{-1e9, -1e9, -1e9}, cl = lo, ch = hi;
    auto grow = [](V3 &l, V3 &h, V3 p) { l = {std::min(l.x, p.x), std::min(l.y, p.y), std::min(l.z, p.z)}; h = {std::max(h.x, p.x), std::max(h.y, p.y), std::max(h.z, p.z)}; };
    auto mid = [](const Tri &t) { return t.a + (t.e + t.f) * (1 / 3.f); };
    for (int i = from; i < to; i++) { const Tri &t = tris[i]; grow(lo, hi, t.a); grow(lo, hi, t.a + t.e); grow(lo, hi, t.a + t.f); grow(cl, ch, mid(t)); }
    nodes[me].lo = lo; nodes[me].hi = hi; nodes[me].first = from; nodes[me].count = to - from; nodes[me].right = 0;
    if (to - from <= 4) return me;
    V3 d = ch - cl; int k = d.x > d.y && d.x > d.z ? 0 : d.y > d.z ? 1 : 2, m = (from + to) / 2;
    std::nth_element(tris.begin() + from, tris.begin() + m, tris.begin() + to, [&](const Tri &p, const Tri &q) { return axis(mid(p), k) < axis(mid(q), k); });
    split(from, m); int r = split(m, to); nodes[me].count = 0; nodes[me].right = r; return me;
  }
  float closest = 1e-4f; // hits nearer than this do not count
  template <class F> bool walk(V3 o, V3 d, float far, Hit &h, F take) const {
    V3 q{1 / (std::fabs(d.x) < 1e-9f ? 1e-9f : d.x), 1 / (std::fabs(d.y) < 1e-9f ? 1e-9f : d.y), 1 / (std::fabs(d.z) < 1e-9f ? 1e-9f : d.z)};
    int stack[64], n = 0; stack[n++] = 0; bool any = false; h.t = far;
    while (n) {
      const Node &b = nodes[stack[--n]]; V3 s = (b.lo - o) * q, e = (b.hi - o) * q;
      float t0 = std::max({std::min(s.x, e.x), std::min(s.y, e.y), std::min(s.z, e.z), 0.f}), t1 = std::min({std::max(s.x, e.x), std::max(s.y, e.y), std::max(s.z, e.z), h.t});
      if (t0 > t1) continue;
      if (!b.count) { int l = int(&b - &nodes[0]) + 1; const Node &L = nodes[l]; float a = 0, c = 0; for (int k = 0; k < 3; k++) { a += axis(d, k) * (axis(L.lo, k) + axis(L.hi, k)); const Node &R = nodes[b.right]; c += axis(d, k) * (axis(R.lo, k) + axis(R.hi, k)); } if (a < c) { stack[n++] = b.right; stack[n++] = l; } else { stack[n++] = l; stack[n++] = b.right; } continue; }
      for (int i = b.first; i < b.first + b.count; i++) {
        const Tri &t = tris[i]; V3 p = cross(d, t.f); float D = dot(t.e, p); if (std::fabs(D) < 1e-12f) continue;
        float k = 1 / D; V3 w = o - t.a; float u = dot(w, p) * k; if (u < 0 || u > 1) continue;
        V3 r = cross(w, t.e); float v = dot(d, r) * k; if (v < 0 || u + v > 1) continue;
        float T = dot(t.f, r) * k; if (T <= closest || T >= h.t) continue;
        Hit g{T, u, v, t.id}; int say = take(g); if (!say) continue; h = g; any = true; if (say == 2) return true;
      }
    }
    return any;
  }
};
