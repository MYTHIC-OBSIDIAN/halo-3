// Cleanroom implementation of downsample_4x4_block pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
#include "cleanroom_taps.hlsli"
CR_LINEAR_TEXTURE(source_sampler, 0);
#define CR_DS_TAP(uv, ox, oy) CR_LINEAR_TAP(source_sampler, (uv), (ox), (oy))
#else
sampler2D cr_src : register(s0);
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_ds_tap, cr_src)
#define CR_DS_TAP(uv, ox, oy) cr_ds_tap((uv), (ox), (oy))
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    float4 sum = 0.0f;
    sum += CR_DS_TAP(input.uv, -1, -1);
    sum += CR_DS_TAP(input.uv,  1, -1);
    sum += CR_DS_TAP(input.uv, -1,  1);
    sum += CR_DS_TAP(input.uv,  1,  1);
    return sum / 4.0f;
}
#endif
