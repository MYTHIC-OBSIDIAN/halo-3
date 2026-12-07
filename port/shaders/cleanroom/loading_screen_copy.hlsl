//@generate screen
//@function vs 9bec91c1e59a117e
//@function ps 8a1afafa0ba50b15
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"
cbuffer MaterialParameters : register(b10) { float4 MP_scale; };
CR_DECL_SAMPLER_2D(source_sampler, 0);
float4 default_ps(CrScreenIn input) : SV_Target
{
    return LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, input.uv * MP_scale.xy);
}
#endif
