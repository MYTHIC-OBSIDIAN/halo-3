//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

float4 meterSample(float2 uv)
{
    float4 mask = linearBitmap(uv);
    float value = 255 * uv.x;
    float level = chud_scalar_output_ABCD.x;
    float previous = chud_scalar_output_ABCD.y;
    float radius = 0.25 * (previous - level);
    float end = level + radius;
    float damage = 0;
    float pulse = chud_scalar_output_EF.x;
    if (value > level)
    {
        if (value < end)
            damage = (value - level) / (end - level);
        else
            damage = 1;
    }

    float4 meter = chud_color_output_D * (1 - pulse) + chud_color_output_E * pulse;
    meter.a = mask.a * ((1 - pulse) * chud_scalar_output_ABCD.w + pulse);
    if (value <= previous)
    {
        float3 base = chud_color_output_A.rgb * (1 - mask.g) + chud_color_output_B.rgb * mask.g;
        meter.rgb = base * (1 - damage) + chud_color_output_C.rgb * damage;
        meter.a = mask.a * (1 - damage) + (mask.a * chud_scalar_output_ABCD.z) * damage;
    }
    return meter;
}

#include "meter_resolve.hlsli"
#endif
