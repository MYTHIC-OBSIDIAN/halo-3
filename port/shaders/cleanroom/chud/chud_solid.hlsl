//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"

HudTarget default_ps(WidgetFragment f)
{
    return hudOutput(chud_color_output_A);
}
#endif
