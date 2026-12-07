// Cleanroom implementation of apply_color_matrix pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer ApplyColorMatrixPS
{
    float4 dest_red;
    float4 dest_green;
    float4 dest_blue;
    float4 dest_alpha;
};
CR_DECL_SAMPLER_2D(source_sampler, 0);
#else
float4 dest_red   : register(c3);
float4 dest_green : register(c4);
float4 dest_blue  : register(c5);
float4 dest_alpha : register(c6);
sampler2D cr_src  : register(s0);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float4 src = CR_SAMPLE_2D(source_sampler, input.uv);
#else
    float4 src = tex2D(cr_src, input.uv);
#endif

    float4 out_rgba;
    out_rgba.r = dot(dest_red,   src);
    out_rgba.g = dot(dest_green, src);
    out_rgba.b = dot(dest_blue,  src);
    out_rgba.a = dot(dest_alpha, src);
    return out_rgba;
}
#endif
