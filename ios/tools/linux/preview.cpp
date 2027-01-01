// preview.cpp : a picture of the app's own data, shaders, bones and camera, drawn ray by ray on the processor. It is not RealityKit:
// the sun, the sky and the last touch of colour are my own version of what the phone does.
//   g++ -O3 -march=native -std=gnu++17 -fsingle-precision-constant -w -pthread -I. preview.cpp -o preview
//   ./preview <data> <pictures as raw> <scene.pose> <out.ppm> [width height rays field]
#include <cstring>
#include <fstream>
#include <map>
#include <string>
#include <thread>
#include "trace.h"
#include "Surfaces.h" // preview.sh makes these two from the .metal files: v.xyz becomes v.xyz()
#include "Fur.h"
#include <glm/gtc/matrix_transform.hpp>
#undef constant
#undef thread
#undef device
#undef kernel
using namespace std; using glm::vec2; using glm::vec3; using glm::vec4; using glm::mat4; using glm::mat3;
using Shader = void (*)(realitykit::surface_parameters);
#pragma pack(push, 1)
struct Point { float p[3]; int8_t n[4], t[4], b[4]; float uv[2]; uint8_t c[4]; float e[2]; };
#pragma pack(pop)
struct Vertex { vec3 p, n, t, b; vec2 uv0, uv1; vec4 c; };
struct Material { Shader shader; string base, normal, rough, metal, glow, extra, shade; };
static map<string, Material> MATERIALS = {
  {"city", {citySurface, "sheet"}}, {"cape", {capeSurface}},
  {"wall", {wallSurface, "block", "block_n", "walls", "walls_n", "plaster", "clouds", "plaster_n"}}, {"facade", {facadeSurface, "block", "block_n", "walls", "walls_n", "plaster", "clouds", "plaster_n"}}, {"roof", {roofSurface, "roof", "roof_n", "", "", "", "clouds"}}, {"tiles", {tileSurface, "rtile", "rtile_n", "", "", "", "clouds"}}, {"ashlar", {wallSurface, "ashlar", "block_n", "", "", "", "clouds"}}, {"plaster", {roofSurface, "plaster", "plaster_n", "", "", "", "clouds"}},
  {"leaf", {leafSurface, "leaves"}}, {"feather", {featherSurface, "feathers"}}, {"plain", {plainSurface}}, {"plume", {plumageSurface}}, {"prop", {propSurface, "props"}}, {"ground", {groundSurface, "dirt", "pave_n", "ground_light", "pave", "asph", "ground_map", "clouds"}}, {"hill", {hillSurface, "", "", "", "", "", "clouds"}}, {"glass", {glassSurface}}, {"water", {waterSurface, "", "", "", "", "", "clouds"}}, {"gazelle", {gazelleSurface}}, {"beast", {beastSurface}}, {"grass", {grassSurface}}, {"metal", {metalSurface}}, {"wood", {woodSurface, "wood", "wood_n"}}, {"bark", {barkSurface, "dirt", "dirt_n"}}, {"fur", {furSurface}}, {"person", {personSurface}}, {"cloth", {clothSurface, "sheet"}}, {"sign", {signSurface, "sheet"}}, {"sky", {skySurface, "", "", "", "", "sky0"}}};
static map<string, metal::Picture> pictures; static metal::Picture blank;
static const metal::Picture *pic(const string &n) { auto i = pictures.find(n); return i == pictures.end() ? &blank : &i->second; }
int main(int argc, char **av) {
  string data = av[1], raw = av[2]; int W = argc > 5 ? atoi(av[5]) : 540, H = argc > 6 ? atoi(av[6]) : 960, RAYS = argc > 7 ? atoi(av[7]) : 4; float field = argc > 8 ? atof(av[8]) : 62;
  for (auto &m : MATERIALS) for (auto *n : {&m.second.base, &m.second.normal, &m.second.rough, &m.second.metal, &m.second.glow, &m.second.extra}) if (!n->empty() && !pictures.count(*n)) {
    ifstream f(raw + "/" + *n + ".raw", ios::binary); if (!f) { fprintf(stderr, "no picture %s\n", n->c_str()); return 1; } int s[2]; f.read((char *)s, 8); auto &p = pictures[*n]; p.w = s[0]; p.h = s[1]; vector<uint8_t> b(s[0] * s[1] * 4); f.read((char *)b.data(), b.size()); p.px.resize(s[0] * s[1]);
    bool color = n->find("_n") == string::npos && *n != "ground_light" && *n != "ground_map" && *n != "sky0" && *n != "clouds"; for (size_t i = 0; i < p.px.size(); i++) { vec4 c(b[i * 4], b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3]); c /= 255.f; if (color) { vec3 q(c); q = q * (q * (q * .305306f + .682171f) + .012523f); c = vec4(q, c.a); } p.px[i] = c; } }
  // the world
  vector<Vertex> V; struct Tri { uint32_t a, b, c; const Material *m; bool leaf, fur; }; vector<Tri> tris; vector<string> names;
  // a piece of the file is taken when `want` says so; `put` moves its points to their place
  auto load = [&](string file, auto want, auto put) { ifstream f(file[0] == '@' ? raw + "/" + file.substr(1) : data + file, ios::binary); vector<char> b((istreambuf_iterator<char>(f)), {}); char *p = b.data() + 4; uint32_t n = *(uint32_t *)p; p += 4; struct Head { char name[24]; uint32_t v0, vn, i0, in; float lo[3], hi[3]; }; Head *h = (Head *)p; Point *pt = (Point *)(h + n); uint32_t nv = h[n - 1].v0 + h[n - 1].vn; uint32_t *ix = (uint32_t *)(pt + nv);
    uint32_t base = V.size(); V.resize(base + nv); for (uint32_t i = 0; i < nv; i++) { Point &q = pt[i]; Vertex &v = V[base + i]; v.p = {q.p[0], q.p[1], q.p[2]}; v.n = vec3(q.n[0], q.n[1], q.n[2]) / 127.f; v.t = vec3(q.t[0], q.t[1], q.t[2]) / 127.f; v.b = glm::cross(v.n, v.t) * (q.n[3] < 0 ? -1.f : 1.f); v.uv0 = {q.uv[0], q.uv[1]}; v.uv1 = {q.e[0], q.e[1]}; v.c = vec4(q.c[0], q.c[1], q.c[2], q.c[3]) / 255.f; }
    for (uint32_t k = 0; k < n; k++) { string nm = h[k].name; size_t dot = nm.find('.'); if (!want(dot == string::npos ? "" : nm.substr(dot + 1))) continue; nm = nm.substr(0, dot); for (uint32_t i = 0; i < h[k].vn; i++) put(V[base + h[k].v0 + i]); auto *m = &MATERIALS.at(nm); for (uint32_t i = 0; i < h[k].in; i += 3) tris.push_back({base + h[k].v0 + ix[h[k].i0 + i], base + h[k].v0 + ix[h[k].i0 + i + 1], base + h[k].v0 + ix[h[k].i0 + i + 2], m, nm == "leaf" || nm == "cloth" || nm == "feather" || nm == "grass", false}); } };
  const char *place = getenv("PLACE"); // a course, by its number: unpacked before (preview.sh)
  load(place ? "/" + string(place) + ".mesh" : "/Nahlaot.mesh", [](string) { return !getenv("ALONE"); }, [](Vertex &) {}); // ALONE: only what the scene file names
  // the scene: the camera, then in any order cats, people and things
  ifstream scene(av[3]); vec3 eye, look; scene >> eye.x >> eye.y >> eye.z >> look.x >> look.y >> look.z; vector<mat4> bodies; string word;
  ifstream cats(data + "/cat.body", ios::binary); vector<char> cb((istreambuf_iterator<char>(cats)), {}); uint32_t *ch = (uint32_t *)cb.data();
  while (scene >> word) {
    if (word == "cat") { // through the app's own compute function
      int coat; float lid; mat4 bones[28], body; scene >> coat >> lid; auto read = [&](mat4 &m) { for (int c = 0; c < 4; c++) for (int r = 0; r < 4; r++) scene >> m[c][r]; }; read(body); for (auto &m : bones) read(m); bodies.push_back(body);
      auto grow = [&](int part, uint32_t from, uint32_t copies, uint32_t layers) { char *p = cb.data() + 8 + ch[1] * 8; for (int i = 0; i < part; i++) p += ch[2 + i * 2] * 32 + ch[3 + i * 2] * 4;
        uint32_t n = ch[2 + part * 2], in = ch[3 + part * 2]; vector<BodyPoint> bp(n); memcpy(bp.data(), p, n * 32); uint32_t *ix = (uint32_t *)(p + n * 32); vector<FurPoint> out(n * copies); FurSetup s{n, from, layers, copies, 1.3f, lid, body}; for (uint32_t i = 0; i < n * copies; i++) growFur(bp.data(), bones, s, out.data(), i);
        uint32_t first = V.size(); for (auto &o : out) V.push_back({{o.place.x, o.place.y, o.place.z}, {o.normal.x, o.normal.y, o.normal.z}, {1, 0, 0}, {0, 1, 0}, o.uv0, o.uv1, o.color}); for (uint32_t c = 0; c < copies; c++) for (uint32_t i = 0; i < in; i += 3) tris.push_back({first + c * n + ix[i], first + c * n + ix[i + 1], first + c * n + ix[i + 2], &MATERIALS.at("fur"), false, from == 1}); };
      if (!coat) { grow(0, 0, 1, 28); grow(1, 1, 28, 28); } else { grow(2 * coat, 0, 1, 12); grow(2 * coat, 1, 12, 12); grow(2 * coat + 1, 0, 1, 12); }
    } else if (word == "bird") { // a piece of birds.things and where it is, as sixteen numbers
      string name; mat4 m; scene >> name; for (int c = 0; c < 4; c++) for (int r = 0; r < 4; r++) scene >> m[c][r];
      load(name == "orange" || name == "football" ? "@loose.things" : name.find("drake") == 0 || name.find("hen") == 0 || name.find("coot") == 0 ? "/waterbirds.things" : name.find("dove") == 0 || name.find("beat") == 0 ? "/birds.things" : "/pigeons.things", [&](string n) { return n == name; }, [&](Vertex &v) { v.p = vec3(m * vec4(v.p, 1)); v.n = normalize(mat3(m) * v.n); v.t = normalize(mat3(m) * v.t); v.b = normalize(mat3(m) * v.b); });
    } else if (word == "gazelle") { // which, place, turn, tip, size, the four numbers of the pose
      string name; vec3 at; float yaw, tip, size; vec4 pose; scene >> name >> at.x >> at.y >> at.z >> yaw >> tip >> size >> pose.x >> pose.y >> pose.z >> pose.w;
      mat4 m = glm::translate(mat4(1), at) * glm::rotate(mat4(1), yaw, vec3(0, 1, 0)) * glm::rotate(mat4(1), tip, vec3(1, 0, 0)) * glm::scale(mat4(1), vec3(size));
      load("/gazelles.things", [&](string n) { return n == name; }, [&](Vertex &v) { realitykit::Values q; q.model = v.p; q.normal = v.n; q.uv1 = v.uv1; q.custom = pose; q.time = 1.3; gazelleLimbs({&q}); v.p += q.offset; v.p = vec3(m * vec4(v.p, 1)); v.n = normalize(mat3(m) * q.normal); });
    } else if (word == "beast") { // which, place, turn, tip, size, the four numbers of the pose
      string name; vec3 at; float yaw, tip, size; vec4 pose; scene >> name >> at.x >> at.y >> at.z >> yaw >> tip >> size >> pose.x >> pose.y >> pose.z >> pose.w;
      mat4 m = glm::translate(mat4(1), at) * glm::rotate(mat4(1), yaw, vec3(0, 1, 0)) * glm::rotate(mat4(1), tip, vec3(1, 0, 0)) * glm::scale(mat4(1), vec3(size));
      load("/beasts.things", [&](string n) { return n == name; }, [&](Vertex &v) { realitykit::Values q; q.model = v.p; q.normal = v.n; q.uv1 = v.uv1; q.color = v.c; q.custom = pose; q.time = 1.3; beastLimbs({&q}); v.p += q.offset; v.p = vec3(m * vec4(v.p, 1)); v.n = normalize(mat3(m) * q.normal); });
    } else if (word == "cape") { // points with their normals and places on the cloth, then triangles, seen from both sides
      uint32_t n, in, first = V.size(); scene >> n >> in; for (uint32_t i = 0; i < n; i++) { Vertex v{}; scene >> v.p.x >> v.p.y >> v.p.z >> v.n.x >> v.n.y >> v.n.z >> v.uv0.x >> v.uv0.y; v.t = {1, 0, 0}; v.b = {0, 1, 0}; V.push_back(v); } vector<uint32_t> ix(in); for (auto &i : ix) scene >> i;
      for (uint32_t i = 0; i < in; i += 3) tris.push_back({first + ix[i], first + ix[i + 1], first + ix[i + 2], &MATERIALS.at("cape"), true, false});
    } else { // name, place, turn, tip, size; a person also has the four numbers of the pose
      string name; vec3 at; float yaw, tip, size; vec4 pose(0); scene >> name >> at.x >> at.y >> at.z >> yaw >> tip >> size; if (word == "person") scene >> pose.x >> pose.y >> pose.z >> pose.w;
      mat4 m = glm::translate(mat4(1), at) * glm::rotate(mat4(1), yaw, vec3(0, 1, 0)) * glm::rotate(mat4(1), tip, vec3(1, 0, 0)) * glm::scale(mat4(1), vec3(size));
      load(word == "person" ? "@people.things" : place ? "/" + string(place) + ".things" : "/Things.mesh", [&](string n) { return n == name || (word == "person" && name.compare(0, 4, "body") == 0 && n == "summer" + name.substr(4)); }, [&](Vertex &v) { if (word == "person") { realitykit::Values q; q.model = v.p; q.normal = v.n; q.uv0 = v.uv0; q.uv1 = v.uv1; q.custom = pose; q.time = 1.3; personLimbs({&q}); v.p += q.offset; v.n = q.normal; } v.p = vec3(m * vec4(v.p, 1)); v.n = normalize(mat3(m) * v.n); v.t = vec3(1, 0, 0); v.b = vec3(0, 1, 0); });
    }
  }
  Tracer T; T.closest = 2e-6f; auto v3 = [](vec3 v) { return V3{v.x, v.y, v.z}; }; for (size_t i = 0; i < tris.size(); i++) T.add(v3(V[tris[i].a].p), v3(V[tris[i].b].p), v3(V[tris[i].c].p), i); T.build();
  // the light
  // The light. Without HOUR it is the baked afternoon (or the evening of course 11). With HOUR=<solar time> and
  // DAYOFYEAR=<1..365, 365 by default> it is the roaming's living light at that hour, worked out as Look.swift
  // works it out: Jerusalem's sun, the lamps, the moon. Keep the two in step.
  vec3 SUNV = normalize(SUN), sunLight = vec3(1.f, .624f, .333f) * 1.655f; const bool EVENING = place && string(place) == "11";
  auto packed = [](float bearing, float height) { return (floorf(fmodf(fmodf(bearing, 360.f) + 360.f, 360.f) * 10.f) * 1000.f + floorf((glm::clamp(height, -1.f, 1.f) + 1.f) / 2.f * 900.f) + 50.f) / 3600000.f; };
  vec4 look4(1.f, 1, 1, (place ? 1.f : 0.f) + packed(220.f, .454f)); float daylight = 1, sunHigh = .454f;
  if (EVENING) { sunLight = vec3(.48f, .68f, 1.f) * 1.655f * .075f; look4 = vec4(3.4f, 1, 1, 2.f + packed(220.f, -.2f)); daylight = 0; sunHigh = -.2f; }
  if (const char *h = getenv("HOUR")) {
    float hour = atof(h), doy = getenv("DAYOFYEAR") ? atof(getenv("DAYOFYEAR")) : 365.f;
    float lat = 31.7767f * 3.14159265f / 180.f, decl = -23.44f * cosf(6.2831853f / 365.f * (doy + 10.f)) * 3.14159265f / 180.f, ang = 15.f * (hour - 12.f) * 3.14159265f / 180.f;
    float s = sinf(lat) * sinf(decl) + cosf(lat) * cosf(decl) * cosf(ang);
    float bearing = fmodf(atan2f(sin(ang), cos(ang) * sin(lat) - tan(decl) * cos(lat)) + 3.14159265f, 6.2831853f) * 180.f / 3.14159265f; if (bearing < 0) bearing += 360.f;
    auto smooth = [](float lo, float hi, float v) { return glm::smoothstep(lo, hi, v); };
    sunHigh = s; daylight = smooth(-.10f, .08f, s); float lamps = 1.f - smooth(-.07f, .05f, s), dark = 1.f - smooth(-.28f, .01f, s);
    float strength = smooth(-.02f, .09f, s) * glm::min(1.18f, .55f + .99f * s);
    float lux = strength * (1.f - dark) + .075f * dark;
    float b = (bearing + 180.f * dark) * 3.14159265f / 180.f, alt = asinf(glm::clamp(s, -1.f, 1.f)) * (1.f - dark) + .663f * dark;
    SUNV = vec3(cosf(alt) * sinf(b), sinf(alt), -cosf(alt) * cosf(b));
    vec3 day = s < .454f ? mix(vec3(1, .42f, .18f), vec3(1, .81f, .61f), smooth(0.f, .454f, s)) : mix(vec3(1, .81f, .61f), vec3(1, .93f, .84f), smooth(.454f, .95f, s));
    vec3 colour = mix(day, vec3(.72f, .84f, 1.f), dark); sunLight = colour * colour * 1.655f * lux;
    float walls = (.25f * daylight + .75f * strength) * (1.f - lamps) + .26f * lamps;
    look4 = vec4(walls, glm::mix(.045f, 1.f, daylight), glm::mix(.55f, 1.f, daylight), (place ? 1.f : 0.f) + packed(bearing, s));
    fprintf(stderr, "hour %.2f day %.0f: sun height %.3f bearing %.0f daylight %.2f lamps %.2f dark %.2f lux %.3f walls %.3f sky %.3f\n", hour, doy, s, bearing, daylight, lamps, dark, lux, walls, look4.y);
  }
  auto sky = [&](vec3 d) { realitykit::Values q; q.model = d; q.glow = pic("sky0"); q.custom = look4; skySurface({&q}); return d.y < 0 ? mix(q.oGlow, mix(vec3(.004f, .004f, .005f), vec3(.153f, .117f, .065f), daylight), glm::smoothstep(0.f, -.07f, d.y)) : q.oGlow; };
  vec3 sh[9] = {}; auto basis = [](vec3 n, float *b) { b[0] = .282095f; b[1] = .488603f * n.y; b[2] = .488603f * n.z; b[3] = .488603f * n.x; b[4] = 1.092548f * n.x * n.y; b[5] = 1.092548f * n.y * n.z; b[6] = .315392f * (3 * n.z * n.z - 1); b[7] = 1.092548f * n.x * n.z; b[8] = .546274f * (n.x * n.x - n.y * n.y); };
  auto on = [](vec3 p) { return 4e-6f + 1.5e-6f * (abs(p.x) + abs(p.y) + abs(p.z)); }; // far from zero a number is less exact, and the next look must start behind this face
  const int N = 20000; for (int i = 0; i < N; i++) { float y = 1 - 2 * (i + .5f) / N, r = sqrt(1 - y * y), a = i * 2.399963f; vec3 d(r * cos(a), y, r * sin(a)); vec3 c = glm::min(sky(d), vec3(6)); float b[9]; basis(d, b); for (int k = 0; k < 9; k++) sh[k] += c * b[k] * (12.56637f / N); }
  auto ambient = [&](vec3 n) { float b[9]; basis(n, b); vec3 c(0); const float A[9] = {1, .6667f, .6667f, .6667f, .25f, .25f, .25f, .25f, .25f}; for (int k = 0; k < 9; k++) c += sh[k] * b[k] * A[k]; return glm::max(c, vec3(0)); };
  vec3 f = normalize(look - eye), right = normalize(glm::cross(f, vec3(0, 1, 0))), upv = glm::cross(right, f); mat4 view(1); view[3] = vec4(-eye, 1);
  float k = tan(field * 3.14159f / 360); vector<vec3> img(W * H); vector<float> solid(W * H); // how much of a dot is not sky: written beside the picture as <out>.a
  static thread_local bool open; const bool LAYER = getenv("LAYER"); // with LAYER the sky is left out
  auto color = [&](vec3 o, vec3 d) {
    vec3 from = o; float gone = 0; open = false; static thread_local vector<int> through; through.clear(); // hairs that this look went between. The skin may lie in the same place, so it does not step past them
    for (int bounce = 0; bounce < 200; bounce++) {
      Hit h; bool hit = T.walk(v3(o), v3(d), 9000, h, [&](const Hit &x) { const Tri &r = tris[x.tri]; if (r.fur && find(through.begin(), through.end(), x.tri) != through.end()) return 0; return r.leaf || dot(glm::cross(V[r.b].p - V[r.a].p, V[r.c].p - V[r.a].p), d) <= 0 ? 1 : 0; }); // the back of a face is not there, and its twin may lie in the same place
      realitykit::Values q; q.custom = look4; q.roughScale = glm::min(look4.x, 1.f); q.metalScale = (sunHigh + 1) / 2; q.toView = view; q.time = 1.3; q.view = -d; vec3 at, n, t(1, 0, 0), b(0, 1, 0); const Material *m;
      if (!hit) { open = true; return sky(d); }
      else { const Tri &r = tris[h.tri]; const Vertex &A = V[r.a], &B = V[r.b], &C = V[r.c]; float w = 1 - h.u - h.v; auto I = [&](auto x, auto y, auto z) { return x * w + y * h.u + z * h.v; }; at = o + d * h.t; vec3 g = normalize(glm::cross(B.p - A.p, C.p - A.p)); if (dot(g, d) > 0 && !r.leaf) { gone += h.t + 4e-6f; o = at + d * on(at); continue; }
        n = normalize(I(A.n, B.n, C.n)); t = I(A.t, B.t, C.t); b = I(A.b, B.b, C.b); q.uv0 = I(A.uv0, B.uv0, C.uv0); q.uv1 = I(A.uv1, B.uv1, C.uv1); q.color = I(A.c, B.c, C.c); q.model = at; m = r.m; if (r.leaf && dot(n, d) > 0) n = -n; }
      q.world = at; q.normal = n; q.base = pic(m->base); q.normalMap = pic(m->normal); q.rough = pic(m->rough); q.metal = pic(m->metal); q.glow = pic(m->glow); q.extra = pic(m->extra); q.shade = pic(m->shade); discarded = false; m->shader({&q});
      if (discarded) { if (tris[h.tri].fur) through.push_back(h.tri); else o = at + d * on(at); continue; }
      vec3 N = normalize(t * q.oNormal.x + b * q.oNormal.y + n * q.oNormal.z), E = -d, F0 = mix(vec3(.04f), q.oBase, q.oMetal), alb = q.oBase * (1 - q.oMetal); float nv = glm::max(dot(N, E), .02f);
      vec3 c = q.oGlow + alb * ambient(N) * q.oAO; { vec3 R = reflect(d, N); vec3 F = F0 + (glm::max(vec3(1 - q.oRough), F0) - F0) * pow(1 - nv, 5.f); vec3 s = q.oRough < .25f ? glm::min(sky(R), vec3(8)) : mix(glm::min(sky(R), vec3(2)), ambient(R), glm::clamp(q.oRough * 1.4f, 0.f, 1.f)); c += s * F * q.oAO; }
      float nl = dot(N, SUNV); if (nl > 0) { Hit s; vec3 so = at + n * .004f; bool dark = T.walk(v3(so), v3(SUNV), 160, s, [&](const Hit &x) { const Tri &r = tris[x.tri]; if (r.fur) return 0; if (!r.leaf) return x.t < .01f && r.m->shader == furSurface ? 0 : 2; vec2 u = V[r.a].uv0 * (1 - x.u - x.v) + V[r.b].uv0 * x.u + V[r.c].uv0 * x.v; return r.m->base.empty() || pic(r.m->base)->look(u, true).a > .42f ? 2 : 0; });
        if (!dark) { vec3 Hh = normalize(SUNV + E); float a = q.oRough * q.oRough, a2 = a * a, nh = glm::max(dot(N, Hh), 0.f), vh = glm::max(dot(E, Hh), 0.f), D = a2 / glm::max(3.14159f * pow(nh * nh * (a2 - 1) + 1, 2.f), 1e-6f), Vv = .5f / glm::max(nl * sqrt(nv * nv * (1 - a2) + a2) + nv * sqrt(nl * nl * (1 - a2) + a2), 1e-4f); vec3 F = F0 + (1.f - F0) * pow(1 - vh, 5.f); c += sunLight * nl * (alb + glm::min(D * Vv, 12.f) * F * 3.14159f); } }
      if (n.y > .7f && m->shader != furSurface) for (auto &body : bodies) if (abs(at.y - body[3].y) < .4f) { // CatBody's shade under the belly, as shadeSurface
        vec3 to = at - vec3(body[3]), along = normalize(vec3(body[2])); float z = dot(to, along), x = length(vec2(to.x, to.z) - vec2(along.x, along.z) * z), wide = .13f * length(vec3(body[0])) * 10; c *= 1 - .55f * pow(glm::clamp(1 - length(vec2(x, z * .62f)) / wide, 0.f, 1.f), 1.6f); }
      return c;
    }
    return vec3(0);
  };
  vector<thread> th; int CPUS = thread::hardware_concurrency(); for (int c = 0; c < CPUS; c++) th.emplace_back([&, c] { for (int y = c; y < H; y += CPUS) for (int x = 0; x < W; x++) { vec3 s(0); int there = 0; for (int r = 0; r < RAYS; r++) { float jx = fract(r * .7548776f + .5f), jy = fract(r * .5698402f + .5f); vec2 q((x + jx) / W * 2 - 1, 1 - (y + jy) / H * 2); vec3 d = normalize(f + right * q.x * k * float(W) / float(H) + upv * q.y * k); vec3 v = color(eye, d); if (LAYER && open) continue; there++; float m = glm::max(v.x, glm::max(v.y, v.z)); if (m > .72f) { float dd = .28f, n = 1 - dd * dd / (m + dd - .72f); v *= n / m; float g = 1 - 1 / (.18f * (m - n) + 1); v = mix(v, vec3(n), g); } s += v; } img[y * W + x] = s / float(glm::max(there, 1)); solid[y * W + x] = there / float(RAYS); } }); for (auto &t : th) t.join();
  ofstream o(av[4], ios::binary); o << "P6\n" << W << " " << H << "\n255\n"; for (auto &c : img) { vec3 e = c * 1.0f; for (int i = 0; i < 3; i++) { float v = e[i]; v = v <= .0031308f ? v * 12.92f : 1.055f * pow(v, 1 / 2.4f) - .055f; v = mix(v, v * v * (3 - 2 * v), .25f); o.put((char)(uint8_t)(glm::clamp(v, 0.f, 1.f) * 255 + .5f)); } }
  if (LAYER) { ofstream a(string(av[4]) + ".a", ios::binary); a << "P5\n" << W << " " << H << "\n255\n"; for (float v : solid) a.put((char)(uint8_t)(v * 255 + .5f)); }
}
