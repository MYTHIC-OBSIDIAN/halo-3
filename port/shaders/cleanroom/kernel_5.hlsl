// Cleanroom implementation of kernel_5 (5-tap arbitrary weighted kernel) pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer Kernel5PS
{
    float4 kernel[5];
};
CR_DECL_SAMPLER_2D(target_sampler, 0);
#define CR_TAP(p) CR_SAMPLE_2D(target_sampler, (p))
#else
float4 kernel[5]    : register(c3);
sampler2D cr_target : register(s0);
#define CR_TAP(p) tex2D(cr_target, (p))
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    float2 px = CR_POST_PIXEL_SIZE.xy;
    float4 sum = kernel[0].z * CR_TAP(input.uv + kernel[0].xy * px)
               + kernel[1].z * CR_TAP(input.uv + kernel[1].xy * px)
               + kernel[2].z * CR_TAP(input.uv + kernel[2].xy * px)
               + kernel[3].z * CR_TAP(input.uv + kernel[3].xy * px)
               + kernel[4].z * CR_TAP(input.uv + kernel[4].xy * px);
    return sum * CR_POST_SCALE;
}
#endif
