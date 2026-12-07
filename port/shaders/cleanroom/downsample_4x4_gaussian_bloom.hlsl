// Cleanroom implementation of downsample_4x4_gaussian_bloom pixel shader.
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
CR_LINEAR_TEXTURE(dark_source_sampler, 0);
#define CR_DARK_TAP(uv, ox, oy) CR_LINEAR_TAP(dark_source_sampler, (uv), (ox), (oy))
#else
float4 intensity_vector : register(c3);
sampler2D cr_dark       : register(s0);
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_dark_tap, cr_dark)
#define CR_DARK_TAP(uv, ox, oy) cr_dark_tap((uv), (ox), (oy))
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float3 accum = 1e-8f;
#else
    float3 accum = 0.0f;
#endif
    float luma_sum = 0.0f;

    float4 tap = CR_DARK_TAP(input.uv, -1, -1);
    tap.rgb *= tap.rgb * CR_DARK_MULT;
    float lum = dot(tap.rgb, intensity_vector.rgb);
    luma_sum += lum * 0.25f;
    float curved = max(lum * CR_POST_SCALE.y, lum - CR_POST_SCALE.x);
    accum += tap.rgb * curved / lum;

    tap = CR_DARK_TAP(input.uv, 1, -1);
    tap.rgb *= tap.rgb * CR_DARK_MULT;
    lum = dot(tap.rgb, intensity_vector.rgb);
    luma_sum += lum * 0.25f;
    curved = max(lum * CR_POST_SCALE.y, lum - CR_POST_SCALE.x);
    accum += tap.rgb * curved / lum;

    tap = CR_DARK_TAP(input.uv, -1, 1);
    tap.rgb *= tap.rgb * CR_DARK_MULT;
    lum = dot(tap.rgb, intensity_vector.rgb);
    luma_sum += lum * 0.25f;
    curved = max(lum * CR_POST_SCALE.y, lum - CR_POST_SCALE.x);
    accum += tap.rgb * curved / lum;

    tap = CR_DARK_TAP(input.uv, 1, 1);
    tap.rgb *= tap.rgb * CR_DARK_MULT;
    lum = dot(tap.rgb, intensity_vector.rgb);
    luma_sum += lum * 0.25f;
    curved = max(lum * CR_POST_SCALE.y, lum - CR_POST_SCALE.x);
    accum += tap.rgb * curved / lum;

    accum /= 4.0f;
    return float4(accum, luma_sum);
}
#endif
