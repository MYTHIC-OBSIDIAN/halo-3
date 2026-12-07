//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

float countMarkers(float4 markers, float lo, float hi)
{
    float4 afterStart = step(lo, markers);
    float4 beforeEnd = step(markers, hi);
    float4 covered = afterStart * beforeEnd;
    return dot(covered, float4(1, 1, 1, 1));
}

float inSpan(float x, float lo, float hi)
{
    return step(lo, x) * step(x, hi);
}

float filmFade(float x, float start, float limit)
{
    float fading = inSpan(x, start, limit);
    float tail = 1 - pow((x - start) / (limit - start), 1.5);
    return fading * tail + (1 - fading);
}

float4 meterSample(float2 uv)
{
    float alpha = linearBitmap(uv).a;
    float x = uv.x;
    float right = x + 1.0 / chud_scalar_output_ABCD.x;
    float ticks = countMarkers(chud_savedfilm_chap1, x, right) + countMarkers(chud_savedfilm_chap2, x, right)
                + countMarkers(chud_savedfilm_chap3, x, right);
    float recording = inSpan(x, chud_savedfilm_data.x, chud_savedfilm_data.z);
    float boundary = countMarkers(float4(chud_savedfilm_data.y, -1, -1, -1), x, right);
    float available = inSpan(x, 0, chud_savedfilm_data.z) * (1 - recording);

    float4 bar = float4(0, 0, 0, filmFade(x, chud_savedfilm_data.y - 0.05, chud_savedfilm_data.y) * alpha);
    float4 mark = float4(0, 0, 0, alpha);
    float4 color = 0;
    color += (chud_color_output_A + bar) * available + (chud_color_output_B + bar) * recording;
    color += boundary * (chud_color_output_D + mark);
    color += ticks * (chud_color_output_C + mark);
    return color;
}

#define HUD_PC_QUAD
#include "meter_resolve.hlsli"
#endif
