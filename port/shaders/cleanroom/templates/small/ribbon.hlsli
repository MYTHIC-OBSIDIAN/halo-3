// Beams, contrails and volume slices carry the same pixel interpolators.
#include "tpl_abi.hlsli"

SAMPLER(2D, base_map);
#if !TPL_ALBEDO(diffuse_only)
SAMPLER(2D, palette);
#if TPL_ALBEDO(palettized_plus_alpha)
SAMPLER(2D, alpha_map);
#endif
#endif

struct RibbonInput
{
    float4 position : TPL_POSITION;
    float4 multiplier : COLOR0;
    float4 add_and_threshold : COLOR1;
    float4 sample_coord : TEXCOORD0;
};

TargetPair default_ps(RibbonInput input)
{
    float2 uv = input.sample_coord.xy;
    float bias = TPL_MIP_BIAS;
    float4 texel = TPL_BIASED_AT(base_map, uv, bias);
#if !TPL_ALBEDO(diffuse_only)
    float2 lookup = float2(texel.r, input.sample_coord.z);
#if TPL_ALBEDO(palettized_plus_alpha)
    float coverage = TPL_BIASED_AT(alpha_map, uv, bias).a;
    texel = float4(TPL_SAMPLE(palette, lookup).rgb, coverage);
#else
    texel = TPL_SAMPLE(palette, lookup);
#endif
#endif
#if category_black_point
    float low = input.add_and_threshold.w;
    float knee = 0.5 * (low + 1);
    texel.a = knee * saturate((texel.a - low) / (knee - low)) + saturate(texel.a - knee);
#endif
    float4 color = texel * input.multiplier;
#if TPL_BLEND(multiply)
    color.rgb = lerp(1, color.rgb, color.a);
#else
    color.rgb += input.add_and_threshold.rgb;
#endif
    return accumulation(color);
}
