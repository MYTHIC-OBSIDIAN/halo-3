//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

HudTarget default_ps(WidgetFragment f)
{
    float4 icon = filteredBitmap(f.uv);
    icon.rgb *= chud_color_output_A.rgb;
    return hudOutput(withHudOpacity(icon));
}
#endif
