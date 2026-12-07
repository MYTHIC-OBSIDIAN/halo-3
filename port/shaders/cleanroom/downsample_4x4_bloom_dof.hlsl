// Cleanroom implementation of downsample_4x4_bloom_dof pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(source_sampler, 0);
CR_DECL_SAMPLER_2D(dark_source_sampler, 1);
#define CR_LDR_TAP(uv, ox, oy) CR_SAMPLE_2D_REG(source_sampler,      0, (uv) + float2((float)(ox), (float)(oy)) * CR_POST_PIXEL_SIZE.xy)
#define CR_HDR_TAP(uv, ox, oy) CR_SAMPLE_2D_REG(dark_source_sampler, 1, (uv) + float2((float)(ox), (float)(oy)) * CR_POST_PIXEL_SIZE.xy)
#else
sampler2D cr_ldr : register(s0);
sampler2D cr_hdr : register(s1);
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_ldr_tap, cr_ldr)
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_hdr_tap, cr_hdr)
#define CR_LDR_TAP(uv, ox, oy) cr_ldr_tap((uv), (ox), (oy))
#define CR_HDR_TAP(uv, ox, oy) cr_hdr_tap((uv), (ox), (oy))
#endif

CrAccumOut default_ps(CrScreenIn input)
{
#if defined(pc)
    float3 accum = 1e-8f;
#else
    float3 accum = 0.0f;
#endif
    accum += cr_decode_accum_mrt(CR_LDR_TAP(input.uv, -1, -1), CR_HDR_TAP(input.uv, -1, -1));
    accum += cr_decode_accum_mrt(CR_LDR_TAP(input.uv,  1, -1), CR_HDR_TAP(input.uv,  1, -1));
    accum += cr_decode_accum_mrt(CR_LDR_TAP(input.uv, -1,  1), CR_HDR_TAP(input.uv, -1,  1));
    accum += cr_decode_accum_mrt(CR_LDR_TAP(input.uv,  1,  1), CR_HDR_TAP(input.uv,  1,  1));
    accum /= 4.0f;

    float peak = max(max(accum.r, accum.g), accum.b);
    float excess = max(peak * CR_POST_SCALE.y, peak - CR_POST_SCALE.x);

    CrAccumOut out_rt;
    out_rt.ldr = float4(accum * (excess / peak), 1.0f);
    out_rt.hdr = float4(accum, 1.0f);
    return out_rt;
}
#endif
