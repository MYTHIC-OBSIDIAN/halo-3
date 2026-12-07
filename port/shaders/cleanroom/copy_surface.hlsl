// Cleanroom implementation of copy_surface pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#define CR_SCREEN_COLOR
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(source_sampler, 0);
#else
sampler2D cr_src : register(s0);
#endif

float4 default_ps(CrScreenColorIn input) : SV_Target
{
#if defined(pc)
    float4 src = CR_SAMPLE_2D(source_sampler, input.uv);
#else
    float4 src = tex2D(cr_src, input.uv);
#endif
    src *= input.color;
    return src * CR_POST_SCALE;
}
#endif
