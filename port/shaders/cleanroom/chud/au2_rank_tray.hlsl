//@generate screen
//@stages vs ps
#define HUD_VERTEX_COLOR
#include "screen.hlsli"
#ifdef PIXEL_SHADER
#include "postprocess.hlsli"
float4 default_ps(HudScreen f) : SV_Target
{
    float opacity = 0.7;
    if (f.uv.x <= 9.0 / 114.0)
        opacity = 0;
    else if (f.uv.x >= 0.5 && f.uv.x < 63.0 / 114.0)
        opacity = 0;
    return float4(0, 0, 0, opacity) * f.color * ps_postprocess_scale;
}
#endif
