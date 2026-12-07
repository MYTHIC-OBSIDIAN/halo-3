// Cleanroom implementation of rotate_2d pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer Rotate2DPS
{
    float2 offset;
};
CR_DECL_SAMPLER_2D(source_sampler, 0);
CR_DECL_SAMPLER_2D(background_sampler, 1);
#else
float2 offset     : register(c3);
sampler2D cr_src  : register(s0);
sampler2D cr_bg   : register(s1);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    float2 rot_uv;
    rot_uv.x = dot(CR_POST_SCALE.xy, input.uv) + offset.x;
    rot_uv.y = dot(CR_POST_SCALE.zw, input.uv) + offset.y;

#if defined(pc)
    float4 fg = CR_SAMPLE_2D_REG(source_sampler, 0, rot_uv);
    float4 bg = CR_SAMPLE_2D_REG(background_sampler, 1, input.uv);
#else
    float4 fg = tex2D(cr_src, rot_uv);
    float4 bg;
    float2 bg_uv = input.uv;
    asm {
        tfetch2D bg, bg_uv, cr_bg, MagFilter = point, MinFilter = point, OffsetX = 0.0, OffsetY = 0.0
    };
#endif
    return bg + fg;
}
#endif
