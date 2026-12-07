// Cleanroom implementation of gradient pixel shader.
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
#if defined(pc)
    float4 result = CR_SAMPLE_2D(source_sampler, input.uv);
#else
    float4 tap_o, tap_x, tap_y;
    float2 uv = input.uv;
    asm {
        tfetch2D tap_o, uv, cr_src, OffsetX = 0, OffsetY = 0
        tfetch2D tap_x, uv, cr_src, OffsetX = 1, OffsetY = 0
        tfetch2D tap_y, uv, cr_src, OffsetX = 0, OffsetY = 1
    };
    float4 dx = tap_x - tap_o;
    float4 dy = tap_y - tap_o;
    float4 result = sqrt(dx * dx + dy * dy);
#endif
    return result * CR_POST_SCALE;
}
#endif
