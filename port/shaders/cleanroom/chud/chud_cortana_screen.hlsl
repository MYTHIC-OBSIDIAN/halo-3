//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#define HUD_ENCODE_FIRST
#include "color.hlsli"
#include "bitmap.hlsli"
#include "cortana.hlsli"

HudTarget default_ps(WidgetFragment f)
{
    float4 camera = withHudOpacity(HUD_READ(basemap_sampler, f.uv));
    return hudOutput(camera * cortana_texcam_colormix_result);
}
#endif
