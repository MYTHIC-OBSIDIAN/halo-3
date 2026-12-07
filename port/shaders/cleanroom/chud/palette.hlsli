#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

HudTarget default_ps(WidgetFragment f)
{
#ifdef HUD_SINGLE_TAP
    float4 mask = HUD_READ(basemap_sampler, f.uv);
#else
    float4 mask = filteredBitmap(f.uv);
#endif
    float3 base = chud_color_output_A.rgb * mask.g + chud_color_output_B.rgb * (1 - mask.g);
    float3 tint = base * (1 - chud_scalar_output_ABCD.x) + chud_color_output_D.rgb * chud_scalar_output_ABCD.x;
    return hudOutput(withHudOpacity(float4(tint + chud_color_output_C.rgb * mask.b, mask.a)));
}
#endif
