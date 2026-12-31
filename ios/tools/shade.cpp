// shade.cpp : how much of the sky each point of a thing sees, from 0 to 1. The same rays as bake.cpp sends for the street, close enough for a chair's slats.
//   c++ -O3 -std=c++17 -pthread shade.cpp -o shade && ./shade in out        (workshop.py builds and calls it)
// in: how many triangles, how many points; nine floats for each triangle; place and normal, six floats, for each point. out: a float for each point, -1 for one buried in the thing itself
#include "trace.h"
#include <cstdint>
#include <cstdio>
#include <thread>
int main(int, char **av) {
  FILE *f = fopen(av[1], "rb"); uint32_t n[2]; if (!f || fread(n, 4, 2, f) != 2) return 1;
  std::vector<float> t(n[0] * 9), p(n[1] * 6), sky(n[1]);
  if (fread(t.data(), 4, t.size(), f) != t.size() || fread(p.data(), 4, p.size(), f) != p.size()) return 1;
  fclose(f);
  Tracer T; for (uint32_t i = 0; i < n[0]; i++) { const float *q = &t[i * 9]; T.add({q[0], q[1], q[2]}, {q[3], q[4], q[5]}, {q[6], q[7], q[8]}, i); }
  T.build();
  const int RAYS = 144, CPUS = 4; std::vector<std::thread> work;
  for (int c = 0; c < CPUS; c++) work.emplace_back([&, c] { for (uint32_t i = c; i < n[1]; i += CPUS) {
    const float *q = &p[i * 6]; V3 m = unit({q[3], q[4], q[5]}), o = V3{q[0], q[1], q[2]} + m * .0015f, a = unit(std::fabs(m.y) < .9f ? cross(m, {0, 1, 0}) : cross(m, {1, 0, 0})), b = cross(m, a);
    int open = 0, buried = 0;
    for (int k = 0; k < RAYS; k++) {
      float turn = 2.399963f * k, r = std::sqrt((k + .5f) / RAYS); V3 d = a * (r * std::cos(turn)) + b * (r * std::sin(turn)) + m * std::sqrt(1 - r * r); Hit h;
      if (!T.walk(o, d, 40, h, [](const Hit &) { return 1; })) { open += d.y > -.05f; continue; }
      buried += h.t < .012f;
    }
    sky[i] = buried > RAYS * .85f ? -1 : float(open) / RAYS;
  } });
  for (auto &w : work) w.join();
  f = fopen(av[2], "wb"); return !f || fwrite(sky.data(), 4, sky.size(), f) != sky.size() || fclose(f);
}
