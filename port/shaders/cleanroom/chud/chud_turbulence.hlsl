//@generate chud_simple
//@stages vs ps
//@entry default
//@entry albedo
//@entry dynamic_light
#define HUD_CUSTOM_VERTEX
#include "widget.hlsli"

#ifdef VERTEX_SHADER
CrScreenIn default_vs(WidgetVertex v)
{
    CrScreenIn f;
    float3 p = widgetPosition(v.local);
    f.pos = projectWidget(p);
    f.uv = widgetUV(v.uv);
    return f;
}

CrScreenIn albedo_vs(float4 p : POSITION, float4 uv : TEXCOORD0)
{
    CrScreenIn f = { p, uv.xy };
    return f;
}

CrScreenIn dynamic_light_vs(float4 p : SV_Position, float4 uv : TEXCOORD0)
{
    CrScreenIn f = { p, uv.xy };
    return f;
}
#else
#include "color.hlsli"
#include "bitmap.hlsli"

HUD_BLOCK(CHUDWidgetPS, 22)
    HUD_FIELD(float4, chud_widget_transform1_ps, c50)
    HUD_FIELD(float4, chud_widget_transform2_ps, c51)
    HUD_FIELD(float4, chud_widget_transform3_ps, c52)
    HUD_FIELD(float4, chud_widget_mirror_ps, c53)
HUD_END

HUD_TEXTURE(chud_turbulence_sampler, 3);

HudTarget default_ps(CrScreenIn f)
{
    float4 bump = filteredBitmap(f.uv);
    clip(bump.a - 0.5);
    float4 signedBump = bump - 0.5;
    float2 mirror = chud_widget_mirror_ps.xy;
    float2 flow = float2(mirror.x * -signedBump.x, mirror.y * signedBump.y);
    // The second projection uses the transformed horizontal displacement.
    flow.x = dot(float3(flow, 0), chud_widget_transform1_ps.xyz);
    flow.y = dot(float3(flow, 0), chud_widget_transform2_ps.xyz);
    return encodeLdr(float4(flow, 0, 0));
}

float4 albedo_ps(CrScreenIn f) : SV_Target
{
    float4 flow = HUD_READ(chud_turbulence_sampler, f.uv);
    flow.xy = (0.04 * 16 * 2) * (flow.xy + (-0.5));
    return flow;
}

float4 dynamic_light_ps(CrScreenIn f) : SV_Target
{
    return HUD_READ(chud_turbulence_sampler, f.uv).zzzz;
}
#endif
