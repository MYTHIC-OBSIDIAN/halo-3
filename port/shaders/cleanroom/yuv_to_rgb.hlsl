// Cleanroom implementation of yuv_to_rgb pixel shader.
//@function ps b8be9f32f317135b
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer YUVToRGBShaderPS
{
    float4 tor;
    float4 tog;
    float4 tob;
    float4 consts;
};

CR_DECL_SAMPLER_2D(tex0, 0);
CR_DECL_SAMPLER_2D(tex1, 1);
CR_DECL_SAMPLER_2D(tex2, 2);
CR_DECL_SAMPLER_2D(tex3, 3);
#else
float4 cr_coeff_r    : register(c3);
float4 cr_coeff_g    : register(c4);
float4 cr_coeff_b    : register(c5);
float4 cr_yuv_params : register(c6);

sampler2D cr_plane_y : register(s0);
sampler2D cr_plane_u : register(s1);
sampler2D cr_plane_v : register(s2);
sampler2D cr_plane_a : register(s3);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    float4 yuva;
    float alpha_sample;
#if defined(pc)
    yuva.x       = CR_SAMPLE_2D_REG(tex0, 0, input.uv).x;
    yuva.y       = CR_SAMPLE_2D_REG(tex1, 1, input.uv).x;
    yuva.z       = CR_SAMPLE_2D_REG(tex2, 2, input.uv).x;
    yuva.w       = consts.x;
    alpha_sample = CR_SAMPLE_2D_REG(tex3, 3, input.uv).x;
    float4 rgba;
    rgba.x = dot(tor, yuva);
    rgba.y = dot(tog, yuva);
    rgba.z = dot(tob, yuva);
    rgba.w = alpha_sample * consts.w;
    return rgba;
#else
    yuva.x       = tex2D(cr_plane_y, input.uv).x;
    yuva.y       = tex2D(cr_plane_u, input.uv).x;
    yuva.z       = tex2D(cr_plane_v, input.uv).x;
    yuva.w       = cr_yuv_params.x;
    alpha_sample = tex2D(cr_plane_a, input.uv).x;
    float4 rgba;
    rgba.x = dot(cr_coeff_r, yuva);
    rgba.y = dot(cr_coeff_g, yuva);
    rgba.z = dot(cr_coeff_b, yuva);
    rgba.w = alpha_sample * cr_yuv_params.w;
    return rgba;
#endif
}
#endif
