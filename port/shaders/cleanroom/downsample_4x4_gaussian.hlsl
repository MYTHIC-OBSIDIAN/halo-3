// Cleanroom implementation of downsample_4x4_gaussian (9-tap 6x6 separable filter) pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
#include "cleanroom_taps.hlsli"
CR_LINEAR_TEXTURE(source_sampler, 0);
#define CR_G_TAP(uv, ox, oy) CR_LINEAR_TAP(source_sampler, (uv), (ox), (oy))
#else
sampler2D cr_src : register(s0);
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_g_tap, cr_src)
#define CR_G_TAP(uv, ox, oy) cr_g_tap((uv), (ox), (oy))
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float4 sum = 1e-8f;
#else
    float4 sum = 0.0f;
#endif
    sum += (0.25f * 0.25f) * CR_G_TAP(input.uv, -2, -2);
    sum += (0.50f * 0.25f) * CR_G_TAP(input.uv,  0, -2);
    sum += (0.25f * 0.25f) * CR_G_TAP(input.uv,  2, -2);
    sum += (0.50f * 0.25f) * CR_G_TAP(input.uv, -2,  0);
    sum += (1.00f * 0.25f) * CR_G_TAP(input.uv,  0,  0);
    sum += (0.50f * 0.25f) * CR_G_TAP(input.uv,  2,  0);
    sum += (0.25f * 0.25f) * CR_G_TAP(input.uv, -2,  2);
    sum += (0.50f * 0.25f) * CR_G_TAP(input.uv,  0,  2);
    sum += (0.25f * 0.25f) * CR_G_TAP(input.uv,  2,  2);
    return sum;
}
#endif
