// Cleanroom implementation of pixel_copy pixel shader.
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

float4 default_ps(CrScreenIn input CR_VPOS_ARG) : SV_Target
{
#if defined(pc)
    return CR_SAMPLE_2D(source_sampler, input.uv * CR_POST_SCALE.xy);
#else
    float2 coord = CR_VPOS_XY(input);
    coord = coord - 8.0f * floor(coord / 8.0f);
    float4 texel;
    asm {
        tfetch2D texel, coord, cr_src, UnnormalizedTextureCoords = true, MagFilter = point, MinFilter = point, MipFilter = point, AnisoFilter = disabled
    };
    return texel;
#endif
}
#endif
