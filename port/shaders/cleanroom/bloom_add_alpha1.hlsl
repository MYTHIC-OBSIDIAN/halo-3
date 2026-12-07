// Cleanroom implementation of bloom_add_alpha1 pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(original_sampler, 0);
CR_DECL_SAMPLER_2D(add_sampler, 1);
#else
sampler2D cr_orig : register(s0);
sampler2D cr_add  : register(s1);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float4 orig = CR_SAMPLE_2D_REG(original_sampler, 0, input.uv);
    float4 addv = CR_SAMPLE_2D_REG(add_sampler, 1, input.uv);
#else
    float4 orig = tex2D(cr_orig, input.uv);
    float4 addv = tex2D(cr_add, input.uv);
#endif
    return float4(CR_POST_SCALE.rgb * orig.rgb + addv.rgb, 1.0f);
}
#endif
