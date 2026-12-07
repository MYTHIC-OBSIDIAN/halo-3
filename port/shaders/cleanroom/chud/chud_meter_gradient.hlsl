//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

float4 meterSample(float2 uv)
{
    float4 mask = linearBitmap(uv);
    float value = chud_scalar_output_EF.x * uv.x;
    float edge = chud_scalar_output_ABCD.x;
    float width = chud_scalar_output_ABCD.y;
    float headroom = chud_scalar_output_EF.x - edge;
    float low = edge - width;
    float high = edge;
    float rampTail = width * 0.25;
    if (headroom < rampTail)
    {
        low += rampTail - headroom;
        high += rampTail - headroom;
    }

    float bright = 0;
    if (value > low)
    {
        if (value <= high)
            bright = (value - low) / (high - low);
        else
            bright = 1;
    }
    bright = pow(bright, 4);

    float4 meter = float4(chud_color_output_D.rgb, mask.a * chud_scalar_output_ABCD.w);
    if (value <= chud_scalar_output_ABCD.x)
    {
        meter.rgb = chud_color_output_A.rgb * (1 - mask.g) + chud_color_output_B.rgb * mask.g
                  + chud_color_output_C.rgb * bright;
        meter.a = mask.a * (1 - bright) + (mask.a * chud_scalar_output_ABCD.z) * bright;
    }
    return meter;
}

#include "meter_resolve.hlsli"
#endif
