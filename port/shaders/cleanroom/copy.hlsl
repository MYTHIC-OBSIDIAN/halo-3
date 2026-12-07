// Cleanroom implementation of copy pixel shader.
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
#if defined(pc)
    return CR_SAMPLE_2D(source_sampler, input.uv * CR_POST_SCALE.xy);
#else
    return tex2D(cr_src, input.uv * CR_POST_SCALE.xy);
#endif
}
#endif
