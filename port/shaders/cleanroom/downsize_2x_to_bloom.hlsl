// Cleanroom implementation of downsize_2x_to_bloom pixel shader.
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

float4 default_ps(CrScreenIn input) : SV_Target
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

#if defined(pc)
    float3 pre_curve = accum;
#endif
    float peak = max(max(accum.r, accum.g), accum.b);
    float excess = max(peak * CR_POST_SCALE.y, peak - CR_POST_SCALE.x);
    accum *= (excess / peak);

#if defined(pc)
    float luma = dot(pre_curve, float3(0.299f, 0.587f, 0.114f));
    return float4(accum, luma);
#else
    return float4(accum, 1.0f);
#endif
}
#endif
