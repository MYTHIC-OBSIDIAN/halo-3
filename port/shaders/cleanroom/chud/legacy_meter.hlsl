//@generate screen
//@stages vs ps
#include "screen.hlsli"
#ifdef PIXEL_SHADER
#include "postprocess.hlsli"
HUD_BLOCK(LegacyMeterPS, 15)
    HUD_FIELD(float4, meter_amount_constant, c6)
HUD_END

HUD_TEXTURE(source_sampler, 0);

float4 default_ps(HudScreen f) : SV_Target
{
    float level = pow(meter_amount_constant.x, 2.2);
    float4 mask = HUD_VIEW_READ(source_sampler, 0, f.uv);
    float headroom = level - (mask.b - 0.5);
    float3 intensity = mask.g * float3(1, 1, 1) + (1 - mask.g) * float3(0.5, 0.5, 0.5);
    bool filled = headroom > 0.5;
    float3 gray = filled ? intensity : 0;
    float opacity = mask.a + mask.g * (filled ? 1 : 0);
    return float4(gray, ps_postprocess_scale.w * opacity);
}
#endif
