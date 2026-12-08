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
    // Fetch by pixel, matching the Xenon branch: the quad spans the EDRAM-pitch
    // alias of the depth buffer (e.g. 1200 wide for 1152, 3520 wide for 3456),
    // so sampling by normalized input.uv stretches the resolved scene/depth
    // horizontally whenever width is not a multiple of 80.
    uint2 ldr_size, hdr_size, depth_size;
    LocalTexture_ldr_sampler.GetDimensions(ldr_size.x, ldr_size.y);
    LocalTexture_hdr_sampler.GetDimensions(hdr_size.x, hdr_size.y);
    LocalTexture_depth_sampler.GetDimensions(depth_size.x, depth_size.y);
    int2 pixel = int2(CR_VPOS_XY(input));
    ldr_val   = LocalTexture_ldr_sampler.Load(int3(min(pixel, int2(ldr_size) - 1), 0));
    hdr_val   = LocalTexture_hdr_sampler.Load(int3(min(pixel, int2(hdr_size) - 1), 0));
    depth_val = LocalTexture_depth_sampler.Load(int3(min(pixel, int2(depth_size) - 1), 0));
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
