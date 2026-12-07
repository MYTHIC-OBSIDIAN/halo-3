// Cleanroom implementation of downsample_2x2 pixel shader.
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
    float2 uv = input.uv * CR_POST_SCALE.xy + CR_POST_SCALE.zw;
#if defined(pc)
    float3 rgb = CR_SAMPLE_2D(source_sampler, uv).rgb;
#else
    float3 rgb = tex2D(cr_src, uv).rgb;
#endif
    return float4(rgb, 1.0f);
}
#endif
