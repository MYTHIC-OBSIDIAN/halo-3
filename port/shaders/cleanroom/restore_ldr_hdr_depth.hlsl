// Cleanroom implementation of restore_ldr_hdr_depth pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(ldr_sampler, 0);
CR_DECL_SAMPLER_2D(hdr_sampler, 1);
CR_DECL_SAMPLER_2D(depth_sampler, 2);
#else
sampler2D cr_ldr   : register(s0);
sampler2D cr_hdr   : register(s1);
sampler2D cr_depth : register(s2);
#endif

struct CrTripleOut
{
    float4 rt[3] : SV_Target0;
};

CrTripleOut default_ps(CrScreenIn input CR_VPOS_ARG)
{
    CrTripleOut out_rt;
    float4 ldr_val, hdr_val, depth_val;

#if defined(pc)
    ldr_val   = CR_SAMPLE_2D_REG(ldr_sampler, 0, input.uv);
    hdr_val   = CR_SAMPLE_2D_REG(hdr_sampler, 1, input.uv);
    depth_val = CR_SAMPLE_2D_REG(depth_sampler, 2, input.uv);
#else
    float2 px = CR_VPOS_XY(input);
    asm {
        tfetch2D ldr_val, px, cr_ldr, UnnormalizedTextureCoords = true
        tfetch2D hdr_val, px, cr_hdr, UnnormalizedTextureCoords = true
    };
    float col = px.x / 80.0f;
    float half_col = frac(col);
    if (half_col >= 0.5f)
        px.x -= 40.0f;
    else
        px.x += 40.0f;
    asm {
        tfetch2D depth_val.zyxw, px, cr_depth, UnnormalizedTextureCoords = true
    };
#endif

    out_rt.rt[0] = depth_val;
    out_rt.rt[1] = ldr_val;
    out_rt.rt[2] = hdr_val;
    return out_rt;
}
#endif
