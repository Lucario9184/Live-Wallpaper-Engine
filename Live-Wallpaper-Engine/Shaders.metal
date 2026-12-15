#include <metal_stdlib>
using namespace metal;

struct VOut {
    float4 position [[position]];
    float2 uv;
};

struct Uniforms {
    float2 resolution;
    float time;
};

// One oversized triangle that covers the whole screen
vertex VOut vs_main(uint vid [[vertex_id]]) {
    float2 pos[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    VOut o;
    o.position = float4(pos[vid], 0, 1);
    o.uv = (pos[vid] + 1.0) * 0.5;
    return o;
}

fragment float4 fs_main(VOut in [[stage_in]],
                        constant Uniforms &u [[buffer(0)]]) {
    float2 p = in.uv * 2.0 - 1.0;
    p.x *= u.resolution.x / u.resolution.y;
    float t = u.time;

    float v = sin(p.x * 3.0 + t)
            + sin(p.y * 4.0 - t * 1.3)
            + sin(length(p) * 6.0 - t * 1.7);

    float3 col = 0.5 + 0.5 * cos(float3(0.0, 2.0, 4.0) + v + t * 0.3);
    return float4(col * 0.8, 1.0);
}
