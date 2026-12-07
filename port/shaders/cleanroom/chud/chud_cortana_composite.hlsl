//@generate chud_simple
//@stages vs ps

#define HUD_CUSTOM_VERTEX
#include "widget.hlsli"

struct CompositeFragment
{
    float4 clipPosition : SV_Position;
    float2 projectedUV : TEXCOORD0;
    float4 virtualPosition : TEXCOORD1;
    float2 filmUV : TEXCOORD2;
    float depth : TEXCOORD3;
};

#ifdef VERTEX_SHADER
CompositeFragment default_vs(WidgetVertex v)
{
    float3 p = widgetPosition(v.local);
    CompositeFragment f;
    f.virtualPosition = float4(p.x / chud_screen_size.z, p.y / chud_screen_size.w, p.z, 0);
    float4 h = projectWidget(p);
    f.clipPosition = h;
    f.projectedUV = float2((h.x + 0.5) / h.z, (1 - (h.y + 0.5)) / h.z);
    f.filmUV = v.uv;
    f.depth = h.z;
    return f;
}
#else
#include "color.hlsli"
#include "bitmap.hlsli"
#include "cortana.hlsli"
#define HUD_POST_BINDING 25
#include "postprocess.hlsli"
HUD_TEXTURE(cortana_sampler, 1);
HUD_TEXTURE(goo_sampler, 2);

float4 scaledView(float2 centered, float scale)
{
    float2 p = (centered * scale) * 0.5 + 0.5;
    return HUD_READ(cortana_sampler, p);
}

float4 ghostImage(float2 uv)
{
    float2 centered = uv * 2 - 1;
    float4 nearCopy = scaledView(centered, 0.8 * cortana_comp_doubling_result.z);
    float4 farCopy = scaledView(centered, 0.5 * cortana_comp_doubling_result.z);
    float4 echoes = nearCopy + farCopy;
    float energy = dot(echoes, cortana_comp_doubling_inmix);
    return cortana_comp_doubling_result.x * cortana_comp_doubling_outmix * energy;
}

float4 solarize(float4 source)
{
    float key = min(1, dot(source, cortana_comp_solarize_inmix));
    float threshold = cortana_comp_solarize_result.x;
    float span = 1 - threshold;
#ifdef pc
    span = max(0.000001, span);
#endif
    float gain = step(threshold, key) * pow(abs((key - threshold) / span), cortana_comp_solarize_result.y);
    return gain * cortana_comp_solarize_outmix;
}

float4 vignetteFilm(float4 scene, float4 portrait, float4 film, float4 pos)
{
    float radius = distance(pos.xy, float2(0.5, 0.5));
    float fade = clamp((radius - cortana_vignette_data.x)
                        / (cortana_vignette_data.y - cortana_vignette_data.x), 0, 1);
    float vignette = pow(fade, 2);
    float strength = 0.5 * portrait.r + vignette;
    return scene * (1 - (0.4 * strength * film + 0.6 * strength));
}

float4 gradeScene(float4 rgb)
{
    float4 homogeneous = float4(rgb.x, rgb.y, rgb.z, 1);
    return float4(mul(homogeneous, ps_postprocess_hue_saturation_matrix), 1);
}

HudTarget default_ps(CompositeFragment f)
{
    float2 uv = f.projectedUV * f.depth;
    float4 scene = cortana_back_colormix_result * HUD_READ(basemap_sampler, uv);
    float4 portrait = HUD_READ(cortana_sampler, uv);
    float4 film = HUD_READ(goo_sampler, f.filmUV);
    scene = gradeScene(scene);

    scene = vignetteFilm(scene, portrait, film, f.virtualPosition);

    portrait += ghostImage(uv);
    portrait += solarize(portrait);
    if (chud_comp_colorize_enabled)
    {
        float key = min(1, dot(portrait, cortana_comp_colorize_inmix));
        portrait = (cortana_comp_colorize_result * key) * cortana_comp_colorize_outmix;
    }
    HudTarget target = { scene + portrait };
    return target;
}
#endif
