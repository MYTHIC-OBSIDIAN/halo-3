// Cleanroom implementation of blend3 pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(tex0_sampler, 0);
CR_DECL_SAMPLER_2D(tex1_sampler, 1);
CR_DECL_SAMPLER_2D(tex2_sampler, 2);
#else
sampler2D cr_tex0 : register(s0);
sampler2D cr_tex1 : register(s1);
sampler2D cr_tex2 : register(s2);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float4 base_rgba = CR_SAMPLE_2D_REG(tex0_sampler, 0, input.uv);
    float4 alt_rgba  = CR_SAMPLE_2D_REG(tex1_sampler, 1, input.uv);
#else
    float4 base_rgba = tex2D(cr_tex0, input.uv);
    float4 alt_rgba  = tex2D(cr_tex1, input.uv);
#endif

    float4 out_rgba;
    out_rgba.rgb = CR_POST_SCALE.r * base_rgba.rgb + CR_POST_SCALE.g * alt_rgba.rgb;
    out_rgba.a   = base_rgba.a;
    return out_rgba;
}
#endif
