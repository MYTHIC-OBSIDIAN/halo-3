#ifndef SC_SURFACE_GLOBALS_HLSLI
#define SC_SURFACE_GLOBALS_HLSLI
#ifdef __spirv__
#define SC_BUFFER(bindingIndex) [[vk::binding(bindingIndex, 0)]]
#else
#define SC_BUFFER(bindingIndex)
#endif

#ifdef pc
// DXIL allocates live global buffers per entry. Vulkan uses the template-wide slots.
SC_BUFFER(0) cbuffer GlobalPS
{
#include "../../global_pixel_fields.hlsli"
};
SC_BUFFER(7) cbuffer ViewPS { float3 Camera_Position_PS; };
SC_BUFFER(8) cbuffer ExposurePS { float4 g_exposure, g_alt_exposure; };
SC_BUFFER(11) cbuffer MiscPS
{
    float2 texture_size, texture_size_pad;
    float4 dynamic_environment_blend, p_render_debug_mode;
    float p_shader_pc_specular_enabled;
    float3 p_shader_pc_specular_enabled_pad;
    float p_shader_pc_albedo_lighting;
    float3 p_shader_pc_albedo_lighting_pad;
    bool LDR_gamma2, HDR_gamma2, actually_calc_albedo, p_lightmap_compress_constant_using_dxt;
    float ps_total_time;
    float3 ps_total_time_pad;
};
#else
// The XDK allocator accounts for engine registers even when an entry only uses
// material constants. Keep these banks visible to passes without a tag register map.
float4 g_exposure : register(c0);
#ifdef SC_MATERIAL_HLSLI
float4 sc_light_coeff[10] : register(c1);
float4 sc_key_direction : register(c11);
float4 sc_other_exposure : register(c12);
float4 sc_key_intensity : register(c13);
float2 texture_size : register(c14);
#endif
float4 dynamic_environment_blend : register(c15);
#ifdef SC_MATERIAL_HLSLI
float3 Camera_Position_PS : register(c16);
float sc_light_count_float : register(c17);
float4 simple_lights[80] : register(c18);
float4 p_render_debug_mode : register(c94);
float2 sc_tile_origin : register(c108);
float4 sc_tile_transform : register(c109);
float4 sc_tile_reserved[2] : register(c110);
float4 sc_lightmap_decode[3] : register(c210);
float4 sc_distort_bounds : register(c213);
float4 k_ps_active_camo_factor : register(c232);
#endif
bool LDR_gamma2 : register(b14);
bool HDR_gamma2 : register(b15);
#endif

struct CrAccumOut
{
    float4 ldr : SV_Target0;
    float4 hdr : SV_Target1;
};
#endif
