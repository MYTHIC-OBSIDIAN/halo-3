// Numerical sources are Xbox float registers, or bool registers for bool fields.
// PC-only fields have no Xbox register. Padding contributes only to layout.
#include "global_cbuffer.fx"

TPL_BIND(0) cbuffer GlobalPS
{
    CBUFFER_CONST(GlobalPS, float, ps_global_mip_bias, TPL_PC_ONLY)
    CBUFFER_CONST(GlobalPS, float3, ps_global_mip_bias_pad, TPL_PAD)
    CBUFFER_CONST(GlobalPS, float2, ps_global_viewport_res, TPL_PC_ONLY)
    CBUFFER_CONST(GlobalPS, float2, ps_global_viewport_res_pad, TPL_PAD)
    CBUFFER_CONST(GlobalPS, float2, ps_global_viewport_top_left_pixel, TPL_PC_ONLY)
    CBUFFER_CONST(GlobalPS, float2, ps_global_viewport_top_left_pixel_pad, TPL_PAD)
    CBUFFER_CONST(GlobalPS, float2, ps_global_viewport_res_multipliers, TPL_PC_ONLY)
    CBUFFER_CONST(GlobalPS, float2, ps_global_viewport_res_multipliers_pad, TPL_PAD)
    CBUFFER_CONST(GlobalPS, float4, ps_global_viewport_bounds_uv, TPL_PC_ONLY)
    CBUFFER_CONST(GlobalPS, float2, ps_global_render_resolution, TPL_PC_ONLY)
    CBUFFER_CONST(GlobalPS, float2, ps_global_render_resolution_pad, TPL_PAD)
    CBUFFER_CONST(GlobalPS, float2, ps_global_render_pixel_size, TPL_PC_ONLY)
    CBUFFER_CONST(GlobalPS, float2, ps_global_render_pixel_size_pad, TPL_PAD)
    CBUFFER_CONST(GlobalPS, uint, ps_global_is_texture_in_viewport_flags, TPL_PC_ONLY)
};

#if !defined(PIXEL_SHADER) || defined(TPL_DECAL)
TPL_BIND(2) cbuffer DecalPS
{
    CBUFFER_CONST(DecalPS, float, fade, 32)
    CBUFFER_CONST(DecalPS, float3, fade_pad, TPL_PAD)
};
#endif

#if !defined(PIXEL_SHADER) || defined(TPL_CORTANA)
TPL_BIND(7) cbuffer ViewPS
{
    CBUFFER_CONST(ViewPS, float3, Camera_Position_PS, 16)
};
#endif

TPL_BIND(TPL_EXPOSURE_SLOT) cbuffer ExposurePS
{
    CBUFFER_CONST(ExposurePS, float4, g_exposure, 0)
    CBUFFER_CONST(ExposurePS, float4, g_alt_exposure, 12)
};

#if !defined(PIXEL_SHADER) || defined(TPL_CORTANA)
TPL_BIND(9) cbuffer LightingPS
{
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_0, 1)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_1, 2)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_2, 3)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_3, 4)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_4, 5)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_5, 6)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_6, 7)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_7, 8)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_8, 9)
    CBUFFER_CONST(LightingPS, float4, p_lighting_constant_9, 10)
};
#endif

TPL_BIND(TPL_MISC_SLOT) cbuffer MiscPS
{
    CBUFFER_CONST(MiscPS, float2, texture_size, 14)
    CBUFFER_CONST(MiscPS, float2, texture_size_pad, TPL_PAD)
    CBUFFER_CONST(MiscPS, float4, dynamic_environment_blend, 15)
    CBUFFER_CONST(MiscPS, float4, p_render_debug_mode, 94)
    CBUFFER_CONST(MiscPS, float, p_shader_pc_specular_enabled, TPL_PC_ONLY)
    CBUFFER_CONST(MiscPS, float3, p_shader_pc_specular_enabled_pad, TPL_PAD)
    CBUFFER_CONST(MiscPS, float, p_shader_pc_albedo_lighting, TPL_PC_ONLY)
    CBUFFER_CONST(MiscPS, float3, p_shader_pc_albedo_lighting_pad, TPL_PAD)
    CBUFFER_CONST(MiscPS, bool, LDR_gamma2, 14)
    CBUFFER_CONST(MiscPS, bool, HDR_gamma2, 15)
    CBUFFER_CONST(MiscPS, bool, actually_calc_albedo, 0)
    CBUFFER_CONST(MiscPS, bool, p_lightmap_compress_constant_using_dxt, 10)
    CBUFFER_CONST(MiscPS, float, ps_total_time, TPL_PC_ONLY)
    CBUFFER_CONST(MiscPS, float3, ps_total_time_pad, TPL_PAD)
};

#if !defined(PIXEL_SHADER) || defined(TPL_CORTANA)
TPL_BIND(14) cbuffer SimpleLightsPS
{
    CBUFFER_CONST(SimpleLightsPS, float, simple_light_count, 17)
    CBUFFER_CONST(SimpleLightsPS, float3, simple_light_count_pad, TPL_PAD)
    CBUFFER_CONST_ARRAY(SimpleLightsPS, float4, simple_lights, [8][5], 18)
};
#endif

#ifdef TPL_CORTANA
SamplerState GlobalSampler_scene_ldr_texture : register(s15);
Texture2D<float4> GlobalTexture_scene_ldr_texture : register(t15);
#endif

#if !defined(PIXEL_SHADER) || defined(TPL_CORTANA)
TPL_BIND(17) cbuffer DominantLightPS
{
    CBUFFER_CONST(DominantLightPS, float4, k_ps_dominant_light_direction, 11)
    CBUFFER_CONST(DominantLightPS, float4, k_ps_dominant_light_intensity, 13)
};
#endif

#if !defined(PIXEL_SHADER) || defined(TPL_CORTANA)
TPL_BIND(19) cbuffer ActiveCamoPS
{
    CBUFFER_CONST(ActiveCamoPS, float4, k_ps_active_camo_factor, 212)
    CBUFFER_CONST(ActiveCamoPS, float4, k_ps_distort_bounds, 213)
};
#endif

#if !defined(PIXEL_SHADER) || defined(TPL_DECAL)
TPL_BIND(22) cbuffer PlayerEmblemPS
{
    CBUFFER_CONST(PlayerEmblemPS, float4, emblem_color_background_argb, 55)
    CBUFFER_CONST(PlayerEmblemPS, float4, emblem_color_icon1_argb, 56)
    CBUFFER_CONST(PlayerEmblemPS, float4, emblem_color_icon2_argb, 57)
};
#endif
