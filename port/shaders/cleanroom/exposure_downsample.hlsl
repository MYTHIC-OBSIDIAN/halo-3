// Cleanroom implementation of exposure_downsample pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
#include "cleanroom_taps.hlsli"
CR_LINEAR_TEXTURE(source_sampler, 0);
CR_LINEAR_TEXTURE(weight_sampler, 1);
#define CR_SRC_TAP(uv, ox, oy) CR_LINEAR_TAP(source_sampler, (uv), ox, oy)
#define CR_WGT_TAP(uv, ox, oy) CR_LINEAR_TAP(weight_sampler, (uv), ox, oy)
#else
sampler2D cr_src : register(s0);
sampler2D cr_wgt : register(s1);
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_src_tap, cr_src)
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_wgt_tap, cr_wgt)
#define CR_SRC_TAP(uv, ox, oy) cr_src_tap((uv), (ox), (oy))
#define CR_WGT_TAP(uv, ox, oy) cr_wgt_tap((uv), (ox), (oy))
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    float3 stats = 0.0f;
    [unroll]
    for (int ox = -3; ox <= 3; ox += 2)
    {
        [unroll]
        for (int oy = -7; oy <= 7; oy += 2)
        {
            float w = CR_WGT_TAP(input.uv, ox, oy).g;
            float luma = CR_SRC_TAP(input.uv, ox, oy).a;
            stats += w * float3(log2(1e-5f + luma), luma, 1.0f);
        }
    }
    stats.xy /= stats.z;
    stats.y = log2(1e-5f + stats.y);
    return stats.y * CR_POST_SCALE.x + stats.x * (1.0f - CR_POST_SCALE.x);
}
#endif
