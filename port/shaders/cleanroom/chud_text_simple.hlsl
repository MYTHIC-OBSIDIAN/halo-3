//@generate chud_simple
//@stages vs ps
#include "chud/widget.hlsli"

#ifdef PIXEL_SHADER
#include "chud/color.hlsli"
#include "chud/bitmap.hlsli"

HudTarget default_ps(WidgetFragment glyph)
{
    float4 ink = filteredBitmap(glyph.uv);
    float high = max(ink.r, max(ink.g, ink.b));
    float low = min(ink.r, min(ink.g, ink.b));
    float flash = saturate(chud_scalar_output_ABCD.y);
    float4 color = chud_color_output_A * (1 - flash) + chud_color_output_B * flash;
    if (high - low > 0.0002)
        color.rgb = ink.rgb;
    color.a = ink.a;
    return hudOutput(withHudOpacity(color));
}
#endif
