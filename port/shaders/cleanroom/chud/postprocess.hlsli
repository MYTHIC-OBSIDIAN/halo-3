#include "bindings.hlsli"
#ifdef pc
HUD_BLOCK(GlobalPS, 0)
#include "../global_pixel_fields.hlsli"
HUD_END

static bool viewportFlag0 = (ps_global_is_texture_in_viewport_flags & 1u) != 0;
static bool viewportFlag1 = (ps_global_is_texture_in_viewport_flags & 2u) != 0;
static bool viewportFlag2 = (ps_global_is_texture_in_viewport_flags & 4u) != 0;
static float2 viewportOrigin = ps_global_viewport_top_left_pixel * ps_global_render_pixel_size;

float2 mappedUV(float2 uv)
{
    return clamp(viewportOrigin + uv * ps_global_viewport_res_multipliers,
                 ps_global_viewport_bounds_uv.xy, ps_global_viewport_bounds_uv.zw);
}

float2 viewportUV(float2 uv, bool remap)
{
    [branch]
    if (remap)
        uv = mappedUV(uv);
    return uv;
}

float4 sampleViewport(HudImage pair, float2 uv, bool remap)
{
    float2 p = viewportUV(uv, remap);
    return sampleHudImage(pair, p);
}
#endif

#ifndef HUD_POST_BINDING
#define HUD_POST_BINDING 14
#endif
HUD_BLOCK(PostProcessPS, HUD_POST_BINDING)
    HUD_FIELD(float4, ps_postprocess_pixel_size, c1)
    HUD_FIELD(float4, ps_postprocess_scale, c2)
    HUD_FIELD(float4x3, ps_postprocess_hue_saturation_matrix, c218)
    HUD_FIELD(float4, ps_postprocess_contrast, c221)
HUD_END
