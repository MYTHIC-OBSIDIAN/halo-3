// Cleanroom implementation of add pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(original_sampler, 0);
CR_DECL_SAMPLER_2D(add_sampler, 1);
#else
sampler2D cr_base_tex : register(s0);
sampler2D cr_add_tex  : register(s1);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float4 base_rgba = CR_SAMPLE_2D_REG(original_sampler, 0, input.uv);
    float4 add_rgba  = CR_SAMPLE_2D_REG(add_sampler, 1, input.uv);
#else
    float4 base_rgba = tex2D(cr_base_tex, input.uv);
    float4 add_rgba  = tex2D(cr_add_tex, input.uv);
#endif

    float4 result;
    result.rgb = CR_POST_SCALE.rgb * base_rgba.rgb * add_rgba.a + add_rgba.rgb;
    result.a   = add_rgba.a;
    return result;
}
#endif
