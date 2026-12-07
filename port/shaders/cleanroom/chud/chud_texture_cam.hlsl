//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#define HUD_ENCODE_FIRST
#include "color.hlsli"
#include "bitmap.hlsli"

HUD_TEXTURE(texturecam_sampler, 1);

HudTarget default_ps(WidgetFragment f)
{
    float4 mask = HUD_READ(basemap_sampler, f.uv);
    mask.rgb *= HUD_READ(texturecam_sampler, f.uv).rgb;
    return hudOutput(mask);
}
#endif
