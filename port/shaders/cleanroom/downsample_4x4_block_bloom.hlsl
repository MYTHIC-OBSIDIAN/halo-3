// Cleanroom implementation of downsample_4x4_block_bloom pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
#include "cleanroom_taps.hlsli"
cbuffer DownsamplePS
{
    float4 luma_weights;
};

CR_LINEAR_TEXTURE(dark_source_sampler, 0);
#else
float4 cr_luma_weights : register(c3);
sampler2D cr_dark_src : register(s0);

float4 cr_fetch_offset(float2 uv, float ox, float oy)
{
    float4 res;
    asm {
        tfetch2D res, uv, cr_dark_src, MagFilter = linear, MinFilter = linear, OffsetX = ox, OffsetY = oy
    };
    return res;
}
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float3 accum = 1e-8f;
    float3 tap = CR_LINEAR_TAP(dark_source_sampler, input.uv, -1, -1).rgb;
    accum += tap * tap;
    tap = CR_LINEAR_TAP(dark_source_sampler, input.uv,  1, -1).rgb;
    accum += tap * tap;
    tap = CR_LINEAR_TAP(dark_source_sampler, input.uv, -1,  1).rgb;
    accum += tap * tap;
    tap = CR_LINEAR_TAP(dark_source_sampler, input.uv,  1,  1).rgb;
    accum += tap * tap;
    float3 w = luma_weights.rgb;
#else
    float3 accum = 0.0f;
    float4 tap = cr_fetch_offset(input.uv, -1.0f, -1.0f);
    accum += tap.rgb * tap.rgb;
    tap = cr_fetch_offset(input.uv,  1.0f, -1.0f);
    accum += tap.rgb * tap.rgb;
    tap = cr_fetch_offset(input.uv, -1.0f,  1.0f);
    accum += tap.rgb * tap.rgb;
    tap = cr_fetch_offset(input.uv,  1.0f,  1.0f);
    accum += tap.rgb * tap.rgb;
    float3 w = cr_luma_weights.rgb;
#endif

    accum = accum * CR_DARK_MULT / 4.0f;

    float luma = dot(accum, w);
    float bloom_luma = max(luma * CR_POST_SCALE.y, luma - CR_POST_SCALE.x);
    float3 bloom_rgb = accum * (bloom_luma / max(luma, 1e-8f));

    return float4(bloom_rgb, luma);
}
#endif
