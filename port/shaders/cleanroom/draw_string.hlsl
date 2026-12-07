//@generate screen
//@function vs c521eee230411523
//@function ps 284ba4299042f08a
#ifdef VERTEX_SHADER
#define CR_SCREEN_COLOR
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"
cbuffer MaterialParameters : register(b10) { float4 MP_scale; };
CR_DECL_SAMPLER_2D(source_sampler, 0);
float4 default_ps(CrScreenColorIn input) : SV_Target
{
    return LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, input.uv) * input.color * MP_scale;
}
#endif
