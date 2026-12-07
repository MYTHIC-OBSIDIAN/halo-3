#ifdef pc
// Vulkan numbers include unused vertex buffers in the engine's descriptor order.
// DXIL assigns slots to live global buffers in declaration order.
#ifdef __spirv__
#define HG_BUFFER(n) [[vk::binding(n,0)]]
#else
#define HG_BUFFER(n)
#endif
HG_BUFFER(0) cbuffer GlobalPS
{
#include "../../global_pixel_fields.hlsli"
};
HG_BUFFER(7) cbuffer ViewPS { float3 Camera_Position_PS; };
HG_BUFFER(8) cbuffer ExposurePS { float4 g_exposure, g_alt_exposure; };
HG_BUFFER(9) cbuffer LightingPS
{
    float4 p_lighting_constant_0, p_lighting_constant_1, p_lighting_constant_2;
    float4 p_lighting_constant_3, p_lighting_constant_4, p_lighting_constant_5;
    float4 p_lighting_constant_6, p_lighting_constant_7, p_lighting_constant_8, p_lighting_constant_9;
};
static float4 hgGelTransform = p_lighting_constant_4;
HG_BUFFER(11) cbuffer MiscPS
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
HG_BUFFER(14) cbuffer SimpleLightsPS
{
    float simple_light_count;
    float3 simple_light_count_pad;
    float4 simple_lights[16][5];
};
Texture2D<float4> albedo_texture : register(t16);
Texture2D<float4> normal_texture : register(t17);
HG_BUFFER(18) cbuffer DynamicLightPS
{
    float4 k_ps_constant_shadow_alpha;
    bool dynamic_light_shadowing;
};
#define HG_LIGHT(i,k) simple_lights[i][k]
#define HG_POSITION SV_Position
#if HG_PASS == 1
#define HG_COLOR0 SV_Target0
#else
#define HG_COLOR0 SV_Target
#endif
#define HG_COLOR1 SV_Target1
#else
float4 g_exposure : register(c0);
float4 p_dynamic_light_gel_xform : register(c5);
float4 g_alt_exposure : register(c12);
float2 texture_size : register(c14);
float3 Camera_Position_PS : register(c16);
float4 simple_lights[80] : register(c18);
int simple_light_count_int : register(i0);
float4 p_tiling_vpos_offset : register(c108);
bool actually_calc_albedo : register(b0);
bool dynamic_light_shadowing : register(b13);
bool LDR_gamma2 : register(b14);
bool HDR_gamma2 : register(b15);
sampler albedo_texture : register(s10);
sampler normal_texture : register(s11);
#define hgGelTransform p_dynamic_light_gel_xform
#define hgTileOrigin p_tiling_vpos_offset
#define simple_light_count simple_light_count_int
#define HG_LIGHT(i,k) simple_lights[(i)+(k)]
#if HG_PASS == 1
#define HG_POSITION POSITION
#else
#define HG_POSITION VPOS
#endif
#define HG_COLOR0 COLOR0
#define HG_COLOR1 COLOR1
#endif

struct HgTargets
{
    float4 color : HG_COLOR0;
    float4 auxiliary : HG_COLOR1;
};

float3 hgGamma(float3 value)
{
#ifdef pc
    return value <= 0 ? 0 : sqrt(value);
#else
    return sqrt(value);
#endif
}

HgTargets hgExpose(float4 pixel)
{
    HgTargets targets;
    float3 radiance = max(pixel.rgb, 0);
    targets.color = float4(radiance, pixel.a * g_exposure.w);
    targets.auxiliary = float4(radiance / g_exposure.y, pixel.a * g_exposure.z);
    if (LDR_gamma2)
        targets.color.rgb = hgGamma(targets.color.rgb);
    if (HDR_gamma2)
        targets.auxiliary.rgb = hgGamma(targets.auxiliary.rgb);
    return targets;
}
