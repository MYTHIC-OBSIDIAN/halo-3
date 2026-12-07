// Pixel-stage register layout shared by the two render methods.
#ifndef CR_PARTICLE_CUSTOM_PIXEL_ABI
#define CR_PARTICLE_CUSTOM_PIXEL_ABI
#include "pixel_slots.hlsli"
#ifdef pc
#define mipBias ps_global_mip_bias
#define viewportExtent ps_global_viewport_res
#define viewportOrigin ps_global_viewport_top_left_pixel
#define viewportScale ps_global_viewport_res_multipliers
#define viewportBounds ps_global_viewport_bounds_uv
#define renderSize ps_global_render_resolution
#define reciprocalRenderSize ps_global_render_pixel_size
#define viewportTextures ps_global_is_texture_in_viewport_flags
#define cameraWorld Camera_Position_PS
#define exposure g_exposure
#define alternateExposure g_alt_exposure
#define textureSize texture_size
#define environmentBlend dynamic_environment_blend
#define debugMode p_render_debug_mode
#define pcSpecular p_shader_pc_specular_enabled
#define pcAlbedoLighting p_shader_pc_albedo_lighting
#define gammaLdr LDR_gamma2
#define gammaHdr HDR_gamma2
#define shadeMaterial actually_calc_albedo
#define compressedLightmap p_lightmap_compress_constant_using_dxt
#define sceneTime ps_total_time
#define probe0 p_lighting_constant_0
#define probe1 p_lighting_constant_1
#define probe2 p_lighting_constant_2
#define probe3 p_lighting_constant_3
#define probe4 p_lighting_constant_4
#define probe5 p_lighting_constant_5
#define probe6 p_lighting_constant_6
#define probe7 p_lighting_constant_7
#define probe8 p_lighting_constant_8
#define probe9 p_lighting_constant_9
cbuffer GlobalPS CR_GLOBAL_SLOT(b0)
{
#include "../../global_pixel_fields.hlsli"
};
#ifdef CR_CUSTOM_SURFACE
cbuffer ViewPS CR_GLOBAL_SLOT(b7) { float3 cameraWorld; };
#endif
cbuffer ExposurePS CR_GLOBAL_SLOT(b8)
{
    float4 exposure;
    float4 alternateExposure;
};
cbuffer LightingPS CR_GLOBAL_SLOT(b9)
{
    float4 probe0, probe1, probe2, probe3, probe4;
    float4 probe5, probe6, probe7, probe8, probe9;
};
cbuffer MiscPS CR_GLOBAL_SLOT(b11)
{
    float2 textureSize : packoffset(c0);
    float4 environmentBlend : packoffset(c1);
    float4 debugMode : packoffset(c2);
    float pcSpecular : packoffset(c3);
    float pcAlbedoLighting : packoffset(c4);
    bool gammaLdr : packoffset(c5.x);
    bool gammaHdr : packoffset(c5.y);
    bool shadeMaterial : packoffset(c5.z);
    bool compressedLightmap : packoffset(c5.w);
    float sceneTime : packoffset(c6);
};

#else
float4 exposure : register(c0);
float4 alternateExposure : register(c12);
float4 probe0 : register(c1);
float4 probe1 : register(c2);
float4 probe2 : register(c3);
float4 probe3 : register(c4);
float4 probe4 : register(c5);
float4 probe5 : register(c6);
float4 probe6 : register(c7);
float4 probe7 : register(c8);
float4 probe8 : register(c9);
float4 probe9 : register(c10);
bool gammaLdr : register(b14);
bool gammaHdr : register(b15);
bool shadeMaterial : register(b0);
#endif

float3 encodeGamma(float3 rgb)
{
#ifdef pc
    return rgb <= 0 ? 0 : sqrt(rgb);
#else
    return sqrt(rgb);
#endif
}

struct PixelTargets
{
    float4 ldr : CR_TARGET0;
#if !category_render_targets
    float4 hdr : CR_TARGET1;
#endif
};

PixelTargets writeColor(float4 color)
{
    PixelTargets result;
#if category_blend_mode == 2 || category_blend_mode == 4
    result.ldr = color * exposure.w;
#if !category_render_targets
    result.hdr = color * exposure.z;
#endif
#else
#if category_blend_mode == 10
    color.rgb *= color.a;
#endif
    result.ldr = float4(color.rgb, color.a * exposure.w);
#if !category_render_targets
    result.hdr = float4(color.rgb / exposure.y, color.a * exposure.z);
#endif
#endif
    if (gammaLdr) result.ldr.rgb = encodeGamma(result.ldr.rgb);
#if !category_render_targets
    if (gammaHdr) result.hdr.rgb = encodeGamma(result.hdr.rgb);
#endif
    return result;
}

// Coefficients are grouped by polynomial degree and output channel.
float3 projectProbe(float3 n, float3 dc, float4 r1, float4 g1, float4 b1,
                    float4 r2, float4 g2, float4 b2, float4 rr, float4 gg, float4 bb)
{
    float3 firstDegree = float3(dot(n, r1.xyz), dot(n, g1.xyz), dot(n, b1.xyz));
    float3 xy_yz_zx = n * n.yzx;
    float3 crossTerms = float3(dot(xy_yz_zx, r2.xyz), dot(xy_yz_zx, g2.xyz), dot(xy_yz_zx, b2.xyz));
    float4 squares = float4(n * n, 1.0 / 3.0);
    float3 diagonal = float3(dot(squares, rr), dot(squares, gg), dot(squares, bb));
    return (0.886227 * dc + (-1.023328) * firstDegree + (-0.858086) * crossTerms - 0.429043 * diagonal) / 3.14159265;
}
#endif
