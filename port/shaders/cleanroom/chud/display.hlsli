#ifndef HUD_DISPLAY_HLSLI
#define HUD_DISPLAY_HLSLI
#include "bindings.hlsli"

#ifndef HUD_EXPOSURE_BINDING
#define HUD_EXPOSURE_BINDING 8
#endif
#ifndef HUD_MISC_BINDING
#define HUD_MISC_BINDING 11
#endif

HUD_BLOCK(ExposurePS, HUD_EXPOSURE_BINDING)
    HUD_FIELD(float4, g_exposure, c0)
#ifdef pc
    float4 g_alt_exposure;
#endif
HUD_END

#ifdef pc
HUD_BLOCK(MiscPS, HUD_MISC_BINDING)
    float2 texture_size, texture_size_pad;
    float4 dynamic_environment_blend, p_render_debug_mode;
    float p_shader_pc_specular_enabled;
    float3 p_shader_pc_specular_enabled_pad;
    float p_shader_pc_albedo_lighting;
    float3 p_shader_pc_albedo_lighting_pad;
    bool LDR_gamma2, HDR_gamma2, actually_calc_albedo, p_lightmap_compress_constant_using_dxt;
    float ps_total_time;
    float3 ps_total_time_pad;
HUD_END
#else
bool LDR_gamma2 : register(b14);
#endif
#endif
