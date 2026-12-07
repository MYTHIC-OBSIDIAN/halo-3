// Cleanroom implementation of custom_gamma_correct pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#define CR_SCREEN_COLOR
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(surface_sampler, 0);
#else
sampler2D cr_surf : register(s0);
#endif

float4 default_ps(CrScreenColorIn input) : SV_Target
{
#if defined(pc)
    float4 texel = CR_SAMPLE_2D(surface_sampler, input.uv);
#else
    float4 texel = tex2D(cr_surf, input.uv);
#endif

    // Invert 4-segment piecewise-linear Xbox 360 display gamma curve.
    float3 seg0 = texel.rgb * (1023.000f / 255.0f) + (  0.0000f / 255.0f);
    float3 seg1 = texel.rgb * ( 511.500f / 255.0f) + ( 31.7500f / 255.0f);
    float3 seg2 = texel.rgb * ( 255.750f / 255.0f) + ( 63.6250f / 255.0f);
    float3 seg3 = texel.rgb * ( 127.875f / 255.0f) + (127.5625f / 255.0f);
    texel.rgb = min(seg0, min(seg1, min(seg2, seg3)));

    texel.rgb = pow(texel.rgb, 1.95f);
    return texel * CR_POST_SCALE * input.color;
}
#endif
