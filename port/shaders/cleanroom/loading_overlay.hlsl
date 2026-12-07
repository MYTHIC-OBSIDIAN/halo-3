//@generate screen
//@function vs e431f2bb817d95e0
//@function ps e667ea081f46404e
#ifdef VERTEX_SHADER
#include "loading_geometry.hlsli"
cbuffer MaterialParameters : register(b10) { float4 MP_mat_world_view_proj[4]; };
void default_vs(float3 vertex : POSITION, float2 coords : TEXCOORD0, out float4 position : SV_Position, out float2 uv : TEXCOORD0)
{
    position = loading_project(vertex, MP_mat_world_view_proj);
    uv = coords;
}
#else
cbuffer MaterialParameters : register(b10) { float4 MP_composite_control; };
Texture2D<float4> LocalTexture_source_sampler : register(t0);
SamplerState LocalSampler_source_sampler : register(s0);
float4 default_ps(float2 uv : TEXCOORD0) : SV_Target
{
    float2 dx = ddx(uv) * (2.0 / 9), dy = ddy(uv) * (2.0 / 9);
    float4 sum = LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv - dx - dy);
    sum += LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv - dx + dy);
    sum += LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv + dx - dy);
    sum += LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv + dx + dy);
    return sum * 0.25 - (1 - MP_composite_control.x);
}
#endif
