//@generate chud_simple
//@stages vs ps

#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#define HUD_EMBLEM_BINDING 25
#include "emblem.hlsli"

HudTarget default_ps(WidgetFragment f)
{
    return hudOutput(emblemAt(f.uv));
}
#endif
