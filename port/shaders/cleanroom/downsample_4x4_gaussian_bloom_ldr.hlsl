// Cleanroom implementation of downsample_4x4_gaussian_bloom_ldr pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
#include "cleanroom_taps.hlsli"
cbuffer DownsamplePS
{
    float4 intensity_vector;
};
Texture2D<float4> LocalTexture_bloom_sampler : register(t0);
CR_LINEAR_TEXTURE(source_sampler, 1);
#define CR_SRC_TAP(uv, ox, oy) CR_LINEAR_TAP(source_sampler, (uv), ox, oy)
#else
float4 intensity_vector : register(c3);
sampler2D cr_bloom      : register(s0);
sampler2D cr_src        : register(s1);
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_src_tap, cr_src)
CR_DEFINE_OFFSET_FETCH_POINT(cr_bloom_tap, cr_bloom)
#define CR_SRC_TAP(uv, ox, oy) cr_src_tap((uv), (ox), (oy))
#endif

float4 default_ps(CrScreenIn input CR_VPOS_ARG) : SV_Target
{
#if defined(pc)
    float3 accum = 1e-8f;
#else
    float3 accum = 0.0f;
#endif
    static const float w = 0.33f * 0.33f;
    accum += w * CR_SRC_TAP(input.uv, -2, -2).rgb;
    accum += w * CR_SRC_TAP(input.uv,  0, -2).rgb;
    accum += w * CR_SRC_TAP(input.uv,  2, -2).rgb;
    accum += w * CR_SRC_TAP(input.uv, -2,  0).rgb;
    accum += w * CR_SRC_TAP(input.uv,  0,  0).rgb;
    accum += w * CR_SRC_TAP(input.uv,  2,  0).rgb;
    accum += w * CR_SRC_TAP(input.uv, -2,  2).rgb;
    accum += w * CR_SRC_TAP(input.uv,  0,  2).rgb;
    accum += w * CR_SRC_TAP(input.uv,  2,  2).rgb;

    float luma = dot(accum, intensity_vector.rgb);
    float curved = max(luma * CR_POST_SCALE.y, luma - CR_POST_SCALE.x);
    float3 bloom_rgb = accum * (curved / luma);

#ifdef pc
    float4 previous = LocalTexture_bloom_sampler.Load(int3(input.pos.xy, 0));
#else
    float2 prev_uv = (CR_VPOS_XY(input) + 0.5f) * CR_POST_PIXEL_SIZE.xy;
    float4 previous = cr_bloom_tap(prev_uv, 0, 0);
#endif
    return max(float4(bloom_rgb, luma), previous);
}
#endif
