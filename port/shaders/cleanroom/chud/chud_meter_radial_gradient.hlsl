//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

float4 meterSample(float2 uv)
{
    const float pi = 3.141592637;
    float4 icon = linearBitmap(uv);
    icon.rgb *= chud_color_output_A.rgb;
    float filledAngle = chud_scalar_output_ABCD.x * 2 * pi;
    float angle = 2 * pi - (atan2(uv.x - 0.5, uv.y - 0.5) + pi);
    if (filledAngle < angle)
        icon.a = 0;
    return icon;
}

#include "meter_resolve.hlsli"
#endif
