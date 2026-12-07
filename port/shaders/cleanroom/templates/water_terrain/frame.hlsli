#ifdef pc
cbuffer GlobalPS WT_BUFFER(b0)
{
#include "../../global_pixel_fields.hlsli"
};
cbuffer ViewPS WT_BUFFER(b7) { float3 Camera_Position_PS; };
cbuffer ExposurePS WT_BUFFER(b8) { float4 g_exposure; float4 g_alt_exposure; };
cbuffer LightingPS WT_BUFFER(b9)
{
    float4 p_lighting_constant_0, p_lighting_constant_1, p_lighting_constant_2, p_lighting_constant_3;
    float4 p_lighting_constant_4, p_lighting_constant_5, p_lighting_constant_6, p_lighting_constant_7;
    float4 p_lighting_constant_8, p_lighting_constant_9;
};
cbuffer MiscPS WT_BUFFER(b11)
{
    float2 texture_size : packoffset(c0);
    float2 texture_size_pad : packoffset(c0.z);
    float4 dynamic_environment_blend : packoffset(c1);
    float4 p_render_debug_mode : packoffset(c2);
    float p_shader_pc_specular_enabled : packoffset(c3);
    float3 p_shader_pc_specular_enabled_pad : packoffset(c3.y);
    float p_shader_pc_albedo_lighting : packoffset(c4);
    float3 p_shader_pc_albedo_lighting_pad : packoffset(c4.y);
    bool LDR_gamma2 : packoffset(c5.x);
    bool HDR_gamma2 : packoffset(c5.y);
    bool actually_calc_albedo : packoffset(c5.z);
    bool p_lightmap_compress_constant_using_dxt : packoffset(c5.w);
    float ps_total_time : packoffset(c6);
    float3 ps_total_time_pad : packoffset(c6.y);
};
#ifdef WT_WATER
#define WT_COMPRESS_SLOT b12
#define WT_LIGHT_SLOT b13
#else
#define WT_COMPRESS_SLOT b13
#define WT_LIGHT_SLOT b14
#endif
cbuffer LightmapCompressPS WT_BUFFER(WT_COMPRESS_SLOT)
{
    float4 p_lightmap_compress_constant_0, p_lightmap_compress_constant_1, p_lightmap_compress_constant_2;
};
cbuffer SimpleLightsPS WT_BUFFER(WT_LIGHT_SLOT)
{
    float simple_light_count;
    float3 simple_light_count_pad;
    float4 simple_lights[16][5];
};
cbuffer DominantLightPS WT_BUFFER(b17)
{
    float4 k_ps_dominant_light_direction, k_ps_dominant_light_intensity;
};
Texture2D<float4> albedo_texture : register(t16);
Texture2D<float4> normal_texture : register(t17);
Texture2DArray<float4> GlobalTexture_lightprobe_texture_array : register(t13);
SamplerState GlobalSampler_lightprobe_texture_array : register(s13);
Texture2DArray<float4> GlobalTexture_dominant_light_intensity_map : register(t14);
SamplerState GlobalSampler_dominant_light_intensity_map : register(s14);
#define WT_GBUFFER(n,xy) n.Load(int3(xy,0))
#define WT_LIGHT(i,j) simple_lights[i][j]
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
float4 k_ps_dominant_light_direction : register(c11);
float4 k_ps_dominant_light_intensity : register(c13);
float4 dynamic_environment_blend : register(c15);
float3 Camera_Position_PS : register(c16);
float4 simple_lights[80] : register(c18);
int simple_light_count : register(i0);
float4 p_render_debug_mode : register(c94);
float2 tile_origin : register(c108);
float4 p_lightmap_compress_constant_0 : register(c210);
float4 p_lightmap_compress_constant_1 : register(c211);
bool LDR_gamma2 : register(b14);
bool HDR_gamma2 : register(b15);
sampler2D albedo_texture : register(s10);
sampler2D normal_texture : register(s11);
sampler3D GlobalTexture_lightprobe_texture_array : register(s12);
sampler3D GlobalTexture_dominant_light_intensity_map : register(s13);

float4 read_edram(sampler2D tex, float2 pixel)
{
    float4 value;
    asm { tfetch2D value, pixel, tex, UnnormalizedTextureCoords = true, FetchValidOnly = false,
          MinFilter = point, MagFilter = point, MipFilter = point, AnisoFilter = disabled };
    return value;
}
#define WT_GBUFFER(n,xy) read_edram(n, (xy) + tile_origin)
// The Xenos integer loop constant carries the five-register stride.
#define WT_LIGHT(i,j) simple_lights[(i)+(j)]
#endif

float2 material_uv(float2 uv, float4 placement)
{
    return uv * placement.xy + placement.zw;
}

float3 target_gamma(float3 value)
{
#ifdef pc
    return value <= 0 ? 0 : sqrt(value);
#else
    return sqrt(value);
#endif
}

ColorPair store_radiance(float4 light)
{
    ColorPair rt;
    float3 rgb = max(light.rgb, 0);
    float3 hdr = rgb / g_exposure.y;
    rt.primary = float4(rgb, light.a * g_exposure.w);
    rt.secondary = float4(hdr, light.a * g_exposure.z);
    if (LDR_gamma2) rt.primary.rgb = target_gamma(rt.primary.rgb);
    if (HDR_gamma2) rt.secondary.rgb = target_gamma(rt.secondary.rgb);
    return rt;
}
