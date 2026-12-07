//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

HudTarget default_ps(WidgetFragment f)
{
    float4 badge = filteredBitmap(f.uv);
    return hudOutput(withHudOpacity(badge));
}
#endif
