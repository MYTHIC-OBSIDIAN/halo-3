//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

float4 meterSample(float2 uv)
{
    float4 mask = linearBitmap(uv);
    float tUV = (uv.x - chud_texture_bounds.x) / (chud_texture_bounds.y - chud_texture_bounds.x);
    float value = chud_scalar_output_ABCD.y * tUV;
    float edge = chud_scalar_output_ABCD.x;
    float shade = mask.g * 2;
    float highlight = max(1, shade) - 1;
    float white = min(1, shade);
    float3 tint = chud_color_output_A.rgb * (1 - white) + white;
    float start = edge - chud_scalar_output_EF.x * chud_scalar_output_ABCD.y;
    float4 meter = float4(chud_color_output_A.rgb * tint + chud_color_output_A.rgb * highlight, mask.a);

    if (value > edge)
    {
        float emptyAlpha = chud_scalar_output_ABCD.w;
        meter.a *= (1 - mask.b) + emptyAlpha * mask.b;
    }
    else
    {
        float t = max(0, (value - start) / (edge - start)) * mask.b;
        meter.rgb += pow(t, 16);
    }
    return meter;
}

#include "meter_resolve.hlsli"
#endif
