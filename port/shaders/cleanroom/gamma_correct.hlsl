// Cleanroom implementation of gamma_correct pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer GammaCorrectPS
{
    float4 gamma_power;
};
CR_DECL_SAMPLER_2D(surface_sampler, 0);
#else
float4 gamma_power : register(c2);
sampler2D cr_surf  : register(s0);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float4 texel = CR_SAMPLE_2D(surface_sampler, input.uv);
#else
    float4 texel = tex2D(cr_surf, input.uv);
#endif
    texel.rgb = pow(texel.bgr, gamma_power.r);
    return texel;
}
#endif
