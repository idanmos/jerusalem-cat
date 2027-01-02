// The cat's body: its skin follows the bones and carries layer upon layer of fur. Runs once a picture, on the GPU,
// and writes straight into the mesh that RealityKit draws (LowLevelMesh).
#include <metal_stdlib>
using namespace metal;

struct BodyPoint {          // as in cat.body: 32 bytes
    packed_short3 place;    // 6000 to a decimetre
    short eye;              // 1 on the eyes
    packed_char3 normal; char a;
    packed_char3 comb; char b;
    uchar4 coat;            // colour, length of the fur
    uchar4 bones;
    uchar4 weights;
    uint more;              // 1: nasal leather, 2: woven scarf
};
struct FurPoint {           // as FurPoint in CatBody.swift: 64 bytes
    packed_float3 place;
    packed_float3 normal;
    float2 uv0;
    float2 uv1;
    float2 spare;
    float4 color;
};
struct FurSetup {           // as Setup in CatBody.swift
    uint points, first, layers, copies; // the layers of this mesh are first, first + 1 ... ; layer 0 is the skin. More copies than layers: from afar fewer are grown
    float time, lid; uint hero;                    // lid: 1 is an open eye
    float4x4 body;
};

kernel void growFur(device const BodyPoint *body [[buffer(0)]], constant float4x4 *bones [[buffer(1)]], constant FurSetup &set [[buffer(2)]],
                    device FurPoint *out [[buffer(3)]], uint id [[thread_position_in_grid]]) {
    if (id >= set.points * set.copies) return;
    BodyPoint p = body[id % set.points];
    uint layer = id / set.points + set.first;
    if (layer > set.layers) { FurPoint none = {}; none.place = set.body[3].xyz; out[id] = none; return; } // folded up into one point, nothing of it is drawn
    float h = float(layer) / float(set.layers), fur = float(p.coat.a) / 255.0;
    float3 rest = float3(short3(p.place)) / 6000.0, n = normalize(float3(char3(p.normal))), comb = float3(char3(p.comb)) / 127.0, at = rest;
    if (layer > 0) {
        float L = fur * (set.hero ? 0.245 : 0.3), t = set.time;
        float gust = (sin(t * 3.1 + rest.z * 2.4 + rest.y * 1.7) * 0.5 + sin(t * 7.3 + rest.x * 5.0 + rest.z * 4.0) * 0.25);
        float3 lean = comb * 0.95 + float3(0, -0.22, 0) + float3(gust * 0.16, gust * 0.1, 0.12 * gust);
        at += n * L * h * (1.0 - 0.42 * h) + lean * L * h * h * 0.85;
        n = normalize(n + comb * h * 0.35);
    }
    if (p.eye) at.y = 2.965 + (at.y - 2.965) * set.lid;
    float4x4 m = float4x4(0.0);
    for (int i = 0; i < 4; i++) m += bones[p.bones[i]] * (float(p.weights[i]) / 255.0);
    m = set.body * m;
    FurPoint o;
    o.place = (m * float4(at, 1)).xyz;
    o.normal = normalize((m * float4(n, 0)).xyz);
    o.uv0 = rest.xy;
    o.uv1 = float2(rest.z, p.more == 2 ? -3.0 : p.more == 1 ? -2.0 : p.eye ? -1.0 : h + (set.hero ? 2.0 : 0.0));
    o.color = float4(float3(p.coat.rgb) / 255.0, fur);
    o.spare = float2(0);
    out[id] = o;
}
