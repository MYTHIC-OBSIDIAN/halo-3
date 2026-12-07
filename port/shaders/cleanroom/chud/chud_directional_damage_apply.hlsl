//@generate chud_simple
//@stages vs ps

#define HUD_CUSTOM_VERTEX
#include "widget.hlsli"

#ifdef VERTEX_SHADER
WidgetFragment default_vs(WidgetVertex v)
{
    WidgetFragment f;
    float3 p = widgetPosition(v.local);
    f.clipPosition = projectWidget(p);
    f.uv = widgetUV(v.uv);
    float2 screen = float2(f.clipPosition.x + 0.5, 1 - (f.clipPosition.y + 0.5));
    f.micro = (screen - chud_screenshot_info.zw / chud_screen_size.xy) / chud_screenshot_info.xy;
    return f;
}
#else
#include "display.hlsli"
#include "bitmap.hlsli"
HUD_TEXTURE(damage_sampler, 1);

float4 default_ps(WidgetFragment f) : SV_Target
{
    float4 damage = HUD_READ(damage_sampler, f.micro);
    float4 mask = HUD_READ(basemap_sampler, f.uv);
    return float4(damage.rgb * mask.rgb, mask.a * damage.a * g_exposure.w);
}
#endif
