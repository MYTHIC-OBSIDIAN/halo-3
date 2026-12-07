#include "bindings.hlsli"
#ifndef HUD_EMBLEM_BINDING
#define HUD_EMBLEM_BINDING 1
#endif
HUD_BLOCK(PlayerEmblemPS, HUD_EMBLEM_BINDING)
    HUD_FIELD(float4, emblem_color_background_argb, c55)
    HUD_FIELD(float4, emblem_color_icon1_argb, c56)
    HUD_FIELD(float4, emblem_color_icon2_argb, c57)
HUD_END
HUD_TEXTURE(tex0_sampler, 0);
HUD_TEXTURE(tex1_sampler, 1);

// Full coverage and the minimum divisor for unpremultiplying the emblem.
static const float2 inkLimits = float2(1, 0.001);

float coverageChannel(float x, bool inverted)
{
    if (inverted)
        x = inkLimits.x - x;
    return x;
}

float4 emblemAt(float2 uv)
{
    bool extra = emblem_color_background_argb.a != 0;
    bool swapInk = emblem_color_icon1_argb.a != 0;
    bool flipBack = emblem_color_icon2_argb.a != 0;
    float4 glyph = sampleHudImage(tex1_sampler, uv);
    float opacity = coverageChannel(glyph.g, swapInk);
    float4 ink;
    ink.rgb = emblem_color_icon1_argb.rgb * opacity;
    ink.a = opacity;
    if (extra)
    {
        float accent = coverageChannel(glyph.r, swapInk);
        ink.rgb = ink.rgb * (inkLimits.x - accent) + emblem_color_icon2_argb.rgb * accent;
        ink.a = saturate(ink.a + accent);
    }

    float4 backSample = sampleHudImage(tex0_sampler, uv);
    float field = backSample.b;
    if (flipBack)
        field = 1 - field;
    float3 rgb = emblem_color_background_argb.rgb * field * (inkLimits.x - ink.a) + ink.rgb;
    float coverage = saturate(field + ink.a);
    return float4(rgb / max(coverage, inkLimits.y), coverage);
}
