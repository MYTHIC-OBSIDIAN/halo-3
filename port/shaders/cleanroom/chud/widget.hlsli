#ifndef HUD_WIDGET_HLSLI
#define HUD_WIDGET_HLSLI
#include "bindings.hlsli"

struct WidgetVertex
{
    float2 local : POSITION;
    float2 uv : TEXCOORD0;
};

struct WidgetFragment
{
    float4 clipPosition : SV_Position;
    float2 uv : TEXCOORD0;
    float2 micro : TEXCOORD1;
};

#ifdef VERTEX_SHADER
#ifndef pc
// Per-frame exposure, atmosphere, lighting and chud_project_scale_and_offset constants.
float4 frameVS[19] : register(c232);
#endif
HUD_BLOCK(CHUDVS, 20)
    HUD_FIELD(float4, chud_widget_offset, c19)
    HUD_FIELD(float4, chud_widget_transform1, c20)
    HUD_FIELD(float4, chud_widget_transform2, c21)
    HUD_FIELD(float4, chud_widget_transform3, c22)
    HUD_FIELD(float4, chud_screen_size, c23)
    HUD_FIELD(float4, chud_basis_0, c24)
    HUD_FIELD(float4, chud_basis_1, c25)
    HUD_FIELD(float4, chud_basis_2, c26)
    HUD_FIELD(float4, chud_basis_3, c27)
    HUD_FIELD(float4, chud_screen_scale_and_offset, c28)
    HUD_FIELD(float4, chud_project_scale_and_offset, c29)
    HUD_FIELD(float4, chud_widget_mirror, c30)
    HUD_FIELD(float4, chud_screenshot_info, c31)
    HUD_FIELD(float4, chud_texture_transform, c32)
    HUD_FIELD(bool, chud_cortana_vertex, b7)
HUD_END

float2 widgetUV(float2 uv)
{
    return uv * chud_texture_transform.xy + chud_texture_transform.zw;
}

float3 widgetPosition(float2 local)
{
    float3 relative = float3(local, 0) - chud_widget_offset.xyz;
    relative.xy *= chud_widget_mirror.xy;
    float4 p = float4(relative, 1);
    return float3(dot(p, chud_widget_transform1), dot(p, chud_widget_transform2), dot(p, chud_widget_transform3));
}

// Recover the angle from the squared cosine of the corner normals.
float separation(float3 a, float3 b)
{
    float magnitudes = dot(a, a) * dot(b, b);
    float ab = dot(a, b);
    return 0.5 * acos((2 * ab * ab) / magnitudes - 1);
}

float3 rotateArc(float3 a, float3 axis, float sn, float cs)
{
    float parallel = (1 - cs) * (a.x * axis.x + a.y * axis.y + a.z * axis.z);
    float3 perpendicular = float3(
        a.y * axis.z - a.z * axis.y,
        a.z * axis.x - a.x * axis.z,
        a.x * axis.y - a.y * axis.x);
    return float3(
        cs * a.x + parallel * axis.x - sn * perpendicular.x,
        cs * a.y + parallel * axis.y - sn * perpendicular.y,
        cs * a.z + parallel * axis.z - sn * perpendicular.z);
}

float3 arcNormal(float3 a, float3 b, float fraction)
{
    float angle = separation(a, b) * fraction;
    float3 axis = normalize(cross(a, b));
    float sn, cs;
    sincos(angle, sn, cs);
    return rotateArc(a, axis, sn, cs);
}

float2 curvedProjection(float2 uv, float depth)
{
    float3 top = arcNormal(chud_basis_0.xyz, chud_basis_1.xyz, uv.x);
    float3 bottom = arcNormal(chud_basis_3.xyz, chud_basis_2.xyz, uv.x);
    float3 n = normalize(arcNormal(top, bottom, uv.y));
    n = n + n * depth * chud_project_scale_and_offset.w;
    float invDepth = 1.0 / max(chud_project_scale_and_offset.z + n.z, 0.00001);
    float2 screen = float2(
        chud_screen_scale_and_offset.x + chud_screen_scale_and_offset.y
            + chud_screen_scale_and_offset.y * (n.x * chud_project_scale_and_offset.x * invDepth),
        chud_screen_scale_and_offset.z + chud_screen_scale_and_offset.w
            + chud_screen_scale_and_offset.w * (n.y * chud_project_scale_and_offset.y * invDepth));
#ifndef HUD_UNTILED
    screen = screen * chud_screenshot_info.xy + chud_screenshot_info.zw;
#endif
    float2 clipXY = float2((screen.x - chud_screen_size.x / 2) / chud_screen_size.x,
                           (-screen.y + chud_screen_size.y / 2) / chud_screen_size.y);
    return clipXY;
}

float4 projectWidget(float3 p)
{
    float2 uv = float2(p.x / chud_screen_size.z, 1 - p.y / chud_screen_size.w);
    float flatWidth = 10;
    float flatCanvas = 12;
    if (chud_cortana_vertex)
    {
        float2 flat = uv * flatWidth / flatCanvas - 0.5 + 1.0 / flatCanvas;
        return float4(flat, 0.5, 0.5);
    }
    else
        return float4(curvedProjection(uv, p.z), 0.5, 0.5);
}

#ifndef HUD_CUSTOM_VERTEX
WidgetFragment default_vs(WidgetVertex v)
{
    float3 p = widgetPosition(v.local);
    WidgetFragment f;
    f.micro = p.xy * 0.25;
    f.clipPosition = projectWidget(p);
    f.uv = widgetUV(v.uv);
    return f;
}
#endif
#endif
#endif
