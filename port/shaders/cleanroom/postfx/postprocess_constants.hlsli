#ifndef CLEANROOM_POSTPROCESS_CONSTANTS_HLSLI
#define CLEANROOM_POSTPROCESS_CONSTANTS_HLSLI

#ifdef pc
#ifndef PF_POST_SLOT
#define PF_POST_SLOT 14
#endif
PF_BUFFER(ExposurePS, 8)
{
    float4 g_exposure;
    float4 g_alt_exposure;
};
PF_BUFFER(MiscPS, 11)
{
    PF_PADDED(float2, float2, texture_size);
    float4 dynamic_environment_blend;
    float4 p_render_debug_mode;
    PF_PADDED(float, float3, p_shader_pc_specular_enabled);
    PF_PADDED(float, float3, p_shader_pc_albedo_lighting);
    bool LDR_gamma2, HDR_gamma2, actually_calc_albedo, p_lightmap_compress_constant_using_dxt;
    PF_PADDED(float, float3, ps_total_time);
};
PF_BUFFER(PostProcessPS, PF_POST_SLOT)
{
    float4 ps_postprocess_pixel_size;
    float4 ps_postprocess_scale;
    float4x3 ps_postprocess_hue_saturation_matrix;
    float4 ps_postprocess_contrast;
};
#else
// The register names are also part of the XDK constant table.
#define ps_postprocess_pixel_size pixel_size
#define ps_postprocess_scale scale
#define ps_postprocess_hue_saturation_matrix p_postprocess_hue_saturation_matrix
#define ps_postprocess_contrast p_postprocess_contrast
float4 g_exposure : register(c0);
float4 ps_postprocess_pixel_size : register(c1);
float4 ps_postprocess_scale : register(c2);
float4x3 ps_postprocess_hue_saturation_matrix : register(c218);
float4 ps_postprocess_contrast : register(c222);
bool LDR_gamma2 : register(b14);
bool HDR_gamma2 : register(b15);
#endif

#endif
