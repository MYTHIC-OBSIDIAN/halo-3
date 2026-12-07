// Descriptor slots used by the Vulkan shader pack. DXIL assigns unused-stage
// buffers independently; letting DXC allocate them preserves that layout.
#ifdef __spirv__
#define VK_SLOT(slot) [[vk::binding(slot, 0)]]
#else
#define VK_SLOT(slot)
#endif

#ifdef VERTEX_SHADER
#ifdef pc
VK_SLOT(1) cbuffer ViewVS
{
    float4x4 View_Projection;
    float4x4 View;
    float4x2 Screen;
    float4 v_clip_plane;
    float vs_total_time;
    float3 vs_total_time_pad;
    bool v_always_true;
};
#else
float4x4 View_Projection : register(c0);
#endif
#endif

#ifdef PIXEL_SHADER
#ifdef pc
VK_SLOT(8) cbuffer ExposurePS
{
    float4 g_exposure;
    float4 g_alt_exposure;
};

VK_SLOT(9) cbuffer LightingPS
{
    float4 p_lighting_constant_0;
    float4 p_lighting_constant_1;
    float4 p_lighting_constant_2;
    float4 p_lighting_constant_3;
    float4 p_lighting_constant_4;
    float4 p_lighting_constant_5;
    float4 p_lighting_constant_6;
    float4 p_lighting_constant_7;
    float4 p_lighting_constant_8;
    float4 p_lighting_constant_9;
};

VK_SLOT(11) cbuffer MiscPS
{
    float2 texture_size;
    float2 texture_size_pad;
    float4 dynamic_environment_blend;
    float4 p_render_debug_mode;
    float p_shader_pc_specular_enabled;
    float3 p_shader_pc_specular_enabled_pad;
    float p_shader_pc_albedo_lighting;
    float3 p_shader_pc_albedo_lighting_pad;
    bool LDR_gamma2;
    bool HDR_gamma2;
    bool actually_calc_albedo;
    bool p_lightmap_compress_constant_using_dxt;
    float ps_total_time;
    float3 ps_total_time_pad;
};
#else
float4 g_exposure : register(c0);
float4 p_lighting_constant_0 : register(c1);
float4 p_lighting_constant_1 : register(c2);
float4 p_lighting_constant_2 : register(c3);
float4 p_lighting_constant_3 : register(c4);
float4 p_lighting_constant_4 : register(c5);
float4 p_lighting_constant_5 : register(c6);
float4 p_lighting_constant_6 : register(c7);
float4 p_lighting_constant_7 : register(c8);
float4 p_lighting_constant_8 : register(c9);
float4 p_lighting_constant_9 : register(c10);
bool LDR_gamma2 : register(b14);
bool HDR_gamma2 : register(b15);
#endif
#endif
