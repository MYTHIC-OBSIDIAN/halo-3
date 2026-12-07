// Cleanroom implementation of apply_bloom_curve pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(source_sampler, 0);
#else
sampler2D cr_src_tex : register(s0);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float4 texel = CR_SAMPLE_2D(source_sampler, input.uv);
#else
    float4 texel = tex2D(cr_src_tex, input.uv);
#endif

    // Scale RGB into linear-dark range (matching vector-width multiply semantics).
    texel.rgb = (texel * CR_DARK_MULT).rgb;

    // Extract peak channel intensity and evaluate piecewise-linear bloom knee.
    float peak = max(max(texel.r, texel.g), texel.b);
    float excess = max(peak * CR_POST_SCALE.y, peak - CR_POST_SCALE.x);
    float gain = excess / peak;

    texel *= gain;
    return texel / CR_DARK_MULT;
}
#endif
