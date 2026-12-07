//@generate screen
//@stages vs ps
#include "screen.hlsli"
#ifdef PIXEL_SHADER
#include "postprocess.hlsli"
HUD_BLOCK(ShieldMeterPS, 15)
    HUD_FIELD(float4, flash_color, c3)
    HUD_FIELD(float4, gradient_min_color, c4)
    HUD_FIELD(float4, gradient_max_color, c5)
    HUD_FIELD(float4, misc_parameters, c6)
HUD_END

HUD_TEXTURE(source_sampler, 0);

float4 default_ps(HudScreen f) : SV_Target
{
    float4 mask = HUD_VIEW_READ(source_sampler, 0, f.uv);
    float cutoff = misc_parameters.x;
    float alpha = misc_parameters.z;
    float t = 4 * (mask.b + mask.b);
    float3 rgb = (1 - t) * gradient_min_color.rgb + t * gradient_max_color.rgb;
    rgb += (1 - 2 * max(0, rgb.b)) * flash_color.rgb;
    float empty = mask.b + (0.5 - cutoff) > 0.5 ? 1 : 0;
    rgb = (1 - empty) * rgb;
    rgb *= alpha;
    float coverage = mask.a * ps_postprocess_scale.w;
    return float4(rgb * mask.a, coverage);
}
#endif
