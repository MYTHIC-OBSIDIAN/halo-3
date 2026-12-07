//@generate screen
//@stages vs ps
#include "screen.hlsli"
#ifdef PIXEL_SHADER
#include "postprocess.hlsli"
HUD_TEXTURE(original_sampler, 0);
HUD_TEXTURE(add_sampler, 1);
HUD_TEXTURE(chud_overlay, 2);

float4 default_ps(HudScreen f) : SV_Target
{
    float3 scene = HUD_VIEW_READ(original_sampler, 0, f.uv).rgb;
    float3 light = HUD_VIEW_READ(add_sampler, 1, f.uv).rgb;
    float4 overlay = HUD_VIEW_READ(chud_overlay, 2, f.uv);
    return float4(ps_postprocess_scale.rgb * scene * overlay.a + light + overlay.rgb, overlay.a);
}
#endif
