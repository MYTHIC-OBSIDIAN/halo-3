// Cleanroom implementation of downsize_2x_target_with_curve pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(source_sampler, 0);
#else
sampler2D cr_src : register(s0);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    float2 uv = input.uv + 3.0f * CR_POST_PIXEL_SIZE.xy;
#if defined(pc)
    float4 tap = CR_SAMPLE_2D(source_sampler, uv);
#else
    float4 tap = tex2D(cr_src, uv);
#endif
    tap *= tap;
    return tap / 16.0f;
}
#endif
