// The entry name and category switches are the values selected by the tag.
#define CR_EP_default 0
#define CR_EP_albedo 1
#define CR_EP_static_per_pixel 3
#define CR_EP_static_per_vertex 4
#define CR_EP_static_sh 5
#define CR_EP_static_prt_ambient 6
#define CR_EP_static_prt_linear 7
#define CR_EP_static_prt_quadratic 8
#define CR_EP_dynamic_light 9
#define CR_EP_static_per_vertex_color 14
#define CR_EP_dynamic_light_cinematic 17
#define CR_EP_ID_IMPL(e) CR_EP_##e
#define CR_EP_ID(e) CR_EP_ID_IMPL(e)
#ifndef CR_PASS
#define CR_PASS CR_EP_ID(entry_point)
#endif
#define CR_ALBEDO (CR_PASS == 1)
#define CR_LIGHTMAP (CR_PASS == 3)
#define CR_VERTEX_PROBE (CR_PASS == 4)
#define CR_QUADRATIC (CR_PASS >= 5 && CR_PASS <= 8)
#define CR_DYNAMIC (CR_PASS == 9 || CR_PASS == 17)
#define CR_VERTEX_COLOR (CR_PASS == 14)
#define CR_STATIC (CR_LIGHTMAP || CR_VERTEX_PROBE || CR_QUADRATIC)
#define CR_LOCAL_SURFACE (CR_ALBEDO || category_blend_mode == 3)
#define CR_PHONG (category_material_model == 1)

#ifdef pc
#define CR_BEGIN_MATERIAL cbuffer MaterialParameters : register(b10) {
#define CR_END_MATERIAL };
#define CR_PC_VALUE(name, at) float4 MP_##name : packoffset(c##at);
#define CR_VALUE(name, at, reg) CR_PC_VALUE(name, at)
#define CR_FLAG(name, at, reg) bool4 MP_##name : packoffset(c##at);
#define CR_IMAGE(name, at, reg) CR_MAP2D(name, at);
#define CR_CUBE(name, at, reg) TextureCube<float4> MT_##name : register(t##at); SamplerState MS_##name : register(s##at);
#define CR_SHADOW(name, at, reg) Texture2D<float4> MT_##name : register(t##at); SamplerComparisonState MS_##name : register(s##at);
#else
#define CR_BEGIN_MATERIAL
#define CR_END_MATERIAL
#define CR_PC_VALUE(name, at)
#define CR_VALUE(name, at, reg) float4 MP_##name : register(reg);
#define CR_FLAG(name, at, reg) bool MP_##name : register(reg);
#define CR_IMAGE(name, at, reg) CR_MAP2D(name, reg);
#define CR_CUBE(name, at, reg) samplerCUBE name : register(s##reg);
#define CR_SHADOW(name, at, reg) CR_MAP2D(name, reg);
#endif

#if category_albedo == 10
#include "layout_waterfall.hlsli"
#elif category_albedo == 6
#include "layout_overlay.hlsli"
#elif category_material_model == 2
#include "layout_foliage.hlsli"
#elif category_environment_mapping == 1
#include "layout_cutout_reflective.hlsli"
#elif CR_PHONG
#include "layout_cutout_phong.hlsli"
#else
#include "layout_cutout.hlsli"
#endif

#include "pixel_abi.hlsli"

#ifdef pc
cbuffer LightmapCompressPS CR_GLOBAL_SLOT(b13) { float4 probeRanges, sunRanges, spareRanges; };
cbuffer SimpleLightsPS CR_GLOBAL_SLOT(b14)
{
    float lightCount : packoffset(c0);
    float4 lights[16][5] : packoffset(c1);
};
cbuffer DominantLightPS CR_GLOBAL_SLOT(b17) { float4 sunDirection, sunColor; };
cbuffer DynamicLightPS CR_GLOBAL_SLOT(b18) { float4 shadowAlpha; bool shadowed; };
Texture2D<float4> albedo_texture : register(t16);
Texture2D<float4> normal_texture : register(t17);
#define CR_LIGHT_DATA(i, j) lights[i][j]
#else
float3 cameraWorld : register(c16);
float4 sunDirection : register(c11);
float4 sunColor : register(c13);
float4 probeRanges : register(c210);
float4 sunRanges : register(c211);
float4 tileOrigin : register(c108);
float2 textureSize : register(c14);
int lightCount : register(i0);
float4 lightWords[80] : register(c18);
bool shadowed : register(b13);
sampler2D albedo_texture : register(s10);
sampler2D normal_texture : register(s11);
// The Xenos loop counter addresses float4 records directly.
#define CR_LIGHT_DATA(i, j) lightWords[i + j]
#endif
