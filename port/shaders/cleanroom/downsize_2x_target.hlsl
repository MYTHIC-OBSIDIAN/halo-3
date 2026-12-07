// Cleanroom implementation of downsize_2x_target pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(source_sampler, 0);
#define CR_TAP(uv, ox, oy) CR_SAMPLE_2D_OFFSET(source_sampler, (uv), (ox), (oy)).rgb
#else
sampler2D cr_src : register(s0);
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_tap, cr_src)
#define CR_TAP(uv, ox, oy) cr_tap((uv), (ox), (oy)).rgb
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float3 accum = 1e-8f;
#else
    float3 accum = 0.0f;
#endif
    accum += 0.25f * CR_TAP(input.uv, -2, -2);
    accum += 0.50f * CR_TAP(input.uv,  0, -2);
    accum += 0.25f * CR_TAP(input.uv,  2, -2);
    accum += 0.50f * CR_TAP(input.uv, -2,  0);
    accum += 1.00f * CR_TAP(input.uv,  0,  0);
    accum += 0.50f * CR_TAP(input.uv,  2,  0);
    accum += 0.25f * CR_TAP(input.uv, -2,  2);
    accum += 0.50f * CR_TAP(input.uv,  0,  2);
    accum += 0.25f * CR_TAP(input.uv,  2,  2);
    accum /= 4.0f;

    return float4(accum, 1.0f);
}
#endif
