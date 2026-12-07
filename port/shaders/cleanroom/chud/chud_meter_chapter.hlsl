//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

float4 meterSample(float2 uv)
{
    float4 marker = sampleHudImage(basemap_sampler, uv);
    float pixels = 400, stride = 0.1, width = 1.25;
    float chapterIndex;
    float progress = modf(uv.x / stride, chapterIndex);
    if (progress > width / pixels / stride)
        marker.a = 0;
    return marker;
}

#define HUD_CHAPTER_LINES
#define HUD_TAP_RADIUS 0.25
#include "meter_resolve.hlsli"
#endif
