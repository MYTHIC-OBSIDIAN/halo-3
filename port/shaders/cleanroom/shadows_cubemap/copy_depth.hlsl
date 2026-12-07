//@generate screen
//@stages vs ps
#include "screen_vertex.hlsli"

#ifdef PIXEL_SHADER
DECL_IMAGE(source_sampler, 0);
#ifdef pc
VK_SLOT(0) cbuffer GlobalPS
{
#include "../global_pixel_fields.hlsli"
};
VK_SLOT(14) cbuffer PostProcessPS
{
    float4 ps_postprocess_pixel_size;
    float4 ps_postprocess_scale;
    float4x3 ps_postprocess_hue_saturation_matrix;
    float4 ps_postprocess_contrast;
};
#else
float4 ps_postprocess_scale : register(c2);
#endif

#ifndef pc
// The XDK validator assumes a color export even for a depth-only pass.
[validateMicrocode(false)]
#endif
float default_ps(CrScreenIn fragment) : SV_Depth
{
#ifdef pc
    bool viewport = (ps_global_is_texture_in_viewport_flags & 1u) != 0;
    float2 origin = ps_global_viewport_top_left_pixel * ps_global_render_pixel_size;
#endif
    float2 uv = fragment.uv * ps_postprocess_scale.xy;
#ifdef pc
    [branch]
    if (viewport)
        uv = clamp(origin + uv * ps_global_viewport_res_multipliers, ps_global_viewport_bounds_uv.xy, ps_global_viewport_bounds_uv.zw);
#endif
    return READ_IMAGE(source_sampler, uv).x;
}
#endif
