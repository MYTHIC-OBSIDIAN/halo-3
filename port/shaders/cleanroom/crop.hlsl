// Cleanroom implementation of crop pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer CropPS
{
    float4 texcoord_xform;
    float4 crop_bounds;
};
CR_DECL_SAMPLER_2D(source_sampler, 0);
#else
float4 texcoord_xform : register(c3);
float4 crop_bounds    : register(c4);
sampler2D cr_src      : register(s0);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    float2 uv = cr_xform_uv(input.uv, texcoord_xform);
#if defined(pc)
    float4 src = CR_SAMPLE_2D(source_sampler, uv);
#else
    float4 src = tex2D(cr_src, uv);
#endif
    float inside = step(crop_bounds.x, uv.x) * step(uv.x, crop_bounds.z)
                 * step(crop_bounds.y, uv.y) * step(uv.y, crop_bounds.w);
    return src * CR_POST_SCALE * inside;
}
#endif
