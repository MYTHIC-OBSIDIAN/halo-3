//@stages vs ps cs
//@generate s_contrail_vertex
#include "vk_binding.hlsli"
#ifdef COMPUTE_SHADER
#define FX_TRAIL 1
#define FX_PROPERTY_BUFFER Contrail
#define FX_PROPERTY_VK 1
#define FX_PROPERTY_SLOT b0
#define FX_PROPERTY_COUNT 11
#define FX_INPUT_OFFSET 10
FX_VK(2) cbuffer ContrailUpdateVS : register(b1) { float stepSeconds; };
FX_VK(3) cbuffer ContrailState : register(b2) { float4 g_all_state[26]; };
FX_VK(4) cbuffer ContrailIndex : register(b3) { uint2 contrail_index_range; };
#include "packed_state.hlsli"
#define emitter g_all_state
#include "property_curves.hlsli"
RWStructuredBuffer<TrailRecord> trailPool : register(u0);

[numthreads(64,1,1)]
void default_cs(uint threadId : SV_DispatchThreadID)
{
    uint id = threadId + contrail_index_range.x;
    if (id >= contrail_index_range.y) return;
    TrailRecord r = trailPool[id];
    CurveInput inputs = (CurveInput)0;
    inputs.age = r.centerAge.w;
    inputs.randomA = unit_quad(r.seeds);
    float values[11];
    [loop] for (int i=0; i<11; ++i) values[i] = property_value(i, inputs);

    float4 v = half_quad(r.velocity);
    float4 dim = half_quad(r.dimensions);
    dim.zw = property_ramp(2, values[2], true).xy;
    float4 paint = unit_quad(r.paint);
    paint.w = 0;
    float4 rgba = unpack_color(r.color);
    if (inputs.age < 1)
    {
        r.centerAge.w += stepSeconds / half_pair(r.life).y;
        r.centerAge.xyz += v.xyz * stepSeconds;
        v.xyz += property_ramp(0, values[0], true) * stepSeconds;
        dim.xy = float2(values[1], values[9]);
        paint.xyz = frac(float3(values[3], values[8], values[10]));
        rgba = float4(property_ramp(5, values[5], false), values[6]*values[7]);
    }
    r.velocity = half_words(v);
    r.seeds = unit_words(inputs.randomA);
    r.dimensions = half_words(dim);
    r.paint = unit_words(paint);
    r.life = half_bits(half_pair(r.life));
    r.color = color_bits(rgba);
    r.birthColor = color_bits(unpack_color(r.birthColor));
    r.reserved = 0;
    trailPool[id] = r;
}
#elif defined(VERTEX_SHADER) && !defined(pc)
float4 default_vs(int id : INDEX) : POSITION { return float4(1.0, 2.0, 3.0, 4.0); }
#elif defined(PIXEL_SHADER)
#include "simulation_pixel.hlsli"
#endif
