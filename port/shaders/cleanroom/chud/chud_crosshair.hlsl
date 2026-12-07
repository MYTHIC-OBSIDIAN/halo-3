//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

HudTarget default_ps(WidgetFragment f)
{
    float coverage = filteredBitmap(f.uv).a;
    float state = chud_scalar_output_ABCD.x;
    float3 rgb = chud_color_output_A.rgb;
    if (state >= 1)
        rgb = chud_color_output_B.rgb;
    if (state <= -1)
        rgb = chud_color_output_C.rgb;
    return hudOutput(float4(rgb, coverage * chud_scalar_output_EF.w));
}
#endif
