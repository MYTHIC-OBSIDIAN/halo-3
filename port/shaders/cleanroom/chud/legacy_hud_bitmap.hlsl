//@generate screen
//@stages vs ps
#define HUD_VERTEX_COLOR
#include "screen.hlsli"
#ifdef PIXEL_SHADER
#include "postprocess.hlsli"
HUD_TEXTURE(source_sampler, 0);

float4 default_ps(HudScreen f) : SV_Target
{
    float4 glyph = HUD_VIEW_READ(source_sampler, 0, f.uv);
    return float4(glyph.b * f.color.rgb, ps_postprocess_scale.w * glyph.a);
}
#endif
