#ifdef pc
Texture2D<float4> LocalTexture_tex0_sampler : register(t0);
SamplerState LocalSampler_tex0_sampler : register(s0);
Texture2D<float4> LocalTexture_tex1_sampler : register(t1);
SamplerState LocalSampler_tex1_sampler : register(s1);
#define EMBLEM_LAYER(n, uv) LocalTexture_tex##n##_sampler.Sample(LocalSampler_tex##n##_sampler, uv)
#else
float4 emblem_color_background_argb : register(c55);
float4 emblem_color_icon1_argb : register(c56);
float4 emblem_color_icon2_argb : register(c57);
sampler2D emblem0 : register(s0);
sampler2D emblem1 : register(s1);
#define EMBLEM_LAYER(n, uv) tex2D(emblem##n, uv)
#endif

float mask_coverage(float channel, bool inverted)
{
    if (inverted) channel = 1 - channel;
    return channel;
}

float4 badge_color(float2 uv)
{
    bool two_inks = emblem_color_background_argb.a != 0;
    bool invert_icon = emblem_color_icon1_argb.a != 0;
    bool invert_paper = emblem_color_icon2_argb.a != 0;
    float2 icon = EMBLEM_LAYER(1, uv).rg;
    float3 rgb;
    float ink = mask_coverage(icon.g, invert_icon);
    rgb = ink * emblem_color_icon1_argb.rgb;
    if (two_inks)
    {
        float accent = mask_coverage(icon.r, invert_icon);
        rgb = rgb * (1 - accent) + emblem_color_icon2_argb.rgb * accent;
        ink = saturate(ink + accent);
    }
    float paper = mask_coverage(EMBLEM_LAYER(0, uv).b, invert_paper);
    rgb += emblem_color_background_argb.rgb * paper * (1 - ink);
    float coverage = saturate(paper + ink);
    return float4(rgb / max(coverage, 0.001), coverage);
}
