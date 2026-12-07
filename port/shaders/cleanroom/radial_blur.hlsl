// Cleanroom implementation of radial_blur (16-tap radial zoom blur) pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer RadialBlurPS
{
    float4 g_tint;
    float4 g_center_scale;
    float4 BLUR_WEIGHTS0;
    float4 BLUR_WEIGHTS1;
    float4 BLUR_WEIGHTS2;
    float4 BLUR_WEIGHTS3;
};
CR_DECL_SAMPLER_2D(color_sampler, 0);
#define CR_TAP(p) CR_SAMPLE_2D(color_sampler, (p)).rgb
#else
float4 g_tint         : register(c2);
float4 g_center_scale : register(c3);
float4 BLUR_WEIGHTS0  : register(c4);
float4 BLUR_WEIGHTS1  : register(c5);
float4 BLUR_WEIGHTS2  : register(c6);
float4 BLUR_WEIGHTS3  : register(c7);
sampler2D cr_color    : register(s0);
#define CR_TAP(p) tex2D(cr_color, (p)).rgb
#endif

float4 default_ps(CrScreenIn input CR_VPOS_ARG) : SV_Target
{
    float2 center = g_center_scale.xy;
    float2 zoom   = g_center_scale.zw;
    float2 delta  = input.uv - center;

    float weights[16] = {
        BLUR_WEIGHTS0.x, BLUR_WEIGHTS0.y, BLUR_WEIGHTS0.z, BLUR_WEIGHTS0.w,
        BLUR_WEIGHTS1.x, BLUR_WEIGHTS1.y, BLUR_WEIGHTS1.z, BLUR_WEIGHTS1.w,
        BLUR_WEIGHTS2.x, BLUR_WEIGHTS2.y, BLUR_WEIGHTS2.z, BLUR_WEIGHTS2.w,
        BLUR_WEIGHTS3.x, BLUR_WEIGHTS3.y, BLUR_WEIGHTS3.z, BLUR_WEIGHTS3.w
    };

    float3 sum = 0.0f;
    [unroll]
    for (int i = 0; i < 16; ++i)
    {
        float2 uv = center + delta * pow(1.0f + zoom, (float)(i - 15) / 16.0f);
        float edge_mask = saturate(12.0f * uv.x * (1.0f - uv.x) + 1.0f)
                        * saturate(12.0f * uv.y * (1.0f - uv.y) + 1.0f);
        sum += CR_TAP(uv) * weights[i] * edge_mask;
    }
    return float4(sum * g_tint.rgb, 0.0f);
}
#endif
