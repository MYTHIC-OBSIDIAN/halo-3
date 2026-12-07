#include "bindings.hlsli"

#ifdef HUD_VERTEX_COLOR
#define HudScreen CrScreenColorIn
#else
#define HudScreen CrScreenIn
#endif

#ifdef VERTEX_SHADER
HudScreen default_vs(CrScreenVertIn v)
{
    HudScreen f;
    f.uv = v.uv;
    f.pos = float4(v.pos, 1, 1);
#ifdef HUD_VERTEX_COLOR
    f.color = v.color;
#endif
    return f;
}
#endif
