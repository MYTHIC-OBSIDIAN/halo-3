// Cleanroom implementation of spike_blur_vertical pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer SpikeBlurPS
{
    float2 source_pixel_size;
    float2 source_pixel_size_pad;
    float4 offset_delta;
    float3 initial_color;
    float  initial_color_pad;
    float3 delta_color;
    float  delta_color_pad;
};
CR_DECL_SAMPLER_2D(source_sampler, 0);
#define CR_TAP(p) CR_SAMPLE_2D(source_sampler, (p)).rgb
#else
float2 source_pixel_size : register(c1);
float4 offset_delta      : register(c2);
float3 initial_color     : register(c3);
float3 delta_color       : register(c4);
sampler2D cr_src         : register(s0);
#define CR_TAP(p) tex2D(cr_src, (p)).rgb
#endif

float3 cr_sample_linear_x(float2 uv)
{
    uv.x = (uv.x / source_pixel_size.x) - 0.5f;
    float2 base_p = float2(floor(uv.x), uv.y);
    float frac_x = uv.x - base_p.x;
    base_p.x = (base_p.x + 0.5f) * source_pixel_size.x;
    float2 next_p = float2(base_p.x + source_pixel_size.x, base_p.y);
    return (1.0f - frac_x) * CR_TAP(base_p) + frac_x * CR_TAP(next_p);
}

float4 default_ps(CrScreenIn input) : SV_Target
{
    float2 uv = input.uv + offset_delta.xy;
    float3 weight = initial_color;
    float3 sum = weight * cr_sample_linear_x(uv);

    [unroll]
    for (int i = 1; i < 8; ++i)
    {
        weight *= delta_color;
        uv += offset_delta.zw;
        sum += weight * cr_sample_linear_x(uv);
    }
    return float4(sum, 1.0f);
}
#endif
