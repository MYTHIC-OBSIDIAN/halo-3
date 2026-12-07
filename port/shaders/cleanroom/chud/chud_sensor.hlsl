//@generate chud_fancy
//@stages vs ps

#define HUD_CUSTOM_VERTEX
#include "widget.hlsli"

struct SensorFragment
{
    float4 clipPosition : SV_Position;
    float4 tint : COLOR0;
    float2 uv : TEXCOORD0;
    float2 micro : TEXCOORD1;
};

#ifdef VERTEX_SHADER
SensorFragment default_vs(float3 local : POSITION, float4 color : COLOR0, float2 uv : TEXCOORD0)
{
    float3 p = float3(local.xy, 0);
    SensorFragment f;
    f.micro = p.xy * 0.25;
    f.clipPosition = projectWidget(p);
    f.uv = widgetUV(uv);
    f.tint = color;
    return f;
}
#else
#define HUD_ENCODE_FIRST
#include "color.hlsli"
#include "bitmap.hlsli"

HudTarget default_ps(SensorFragment f)
{
    float4 blip = HUD_READ(basemap_sampler, f.uv) * f.tint;
    return hudOutput(withHudOpacity(blip));
}
#endif
