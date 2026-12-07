//@generate screen
//@stages vs ps

#define HUD_VERTEX_COLOR
#include "screen.hlsli"
#ifdef PIXEL_SHADER
#include "emblem.hlsli"
#define HUD_EXPOSURE_BINDING 9
#define HUD_MISC_BINDING 12
#include "color.hlsli"

HudTarget default_ps(HudScreen f)
{
    float4 badge = emblemAt(f.uv);
    badge.a = min(badge.a, f.color.a);
    return encodeLdr(badge);
}
#endif
