// Cleanroom implementation of double_gradient (2D Laplacian magnitude) pixel shader.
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
    float4 tap_o, tap_px, tap_nx, tap_py, tap_ny;
    float2 uv = input.uv;
#if defined(pc)
    tap_o  = LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv, int2( 0,  0));
    tap_px = LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv, int2( 1,  0));
    tap_py = LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv, int2( 0,  1));
    tap_nx = LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv, int2(-1,  0));
    tap_ny = LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv, int2( 0, -1));
#else
    asm {
        tfetch2D tap_o,  uv, cr_src, OffsetX =  0, OffsetY =  0
        tfetch2D tap_px, uv, cr_src, OffsetX =  1, OffsetY =  0
        tfetch2D tap_py, uv, cr_src, OffsetX =  0, OffsetY =  1
        tfetch2D tap_nx, uv, cr_src, OffsetX = -1, OffsetY =  0
        tfetch2D tap_ny, uv, cr_src, OffsetX =  0, OffsetY = -1
    };
#endif
    float4 lap_x = tap_px + tap_nx - 2.0f * tap_o;
    float4 lap_y = tap_py + tap_ny - 2.0f * tap_o;
    float4 mag   = sqrt(lap_x * lap_x + lap_y * lap_y);
    return mag * CR_POST_SCALE;
}
#endif
