#ifndef CR_LIGHTING_BINDINGS
#define CR_LIGHTING_BINDINGS
#include "options.hlsli"
#ifndef pc
#define SV_Target0 COLOR0
#define SV_Target1 COLOR1
#endif
#include "surface_globals.hlsli"

// Expand the surface and BRDF fields into one material buffer and one sampler namespace.
#define SC_MAP(n) SC_TEXTURE(n) SC_FIELD(n##_xform)
#ifdef SHADERPACK_MATERIAL
#ifdef PARAM_ALLOC_PREPROCESS
#define SC_FIELD(n) ___PARAM___(float4 n)
#define CR_BOOL(n) ___PARAM___(bool4 n)
#define SC_TEXTURE(n) ___SAMPLER___(2D n)
#define SC_CUBE(n) ___SAMPLER___(CUBE n)
#define CR_SHADOW(n) ___SAMPLER___(COMPARISON_2D n)
#else
#define SC_FIELD(n)
#define CR_BOOL(n)
#define SC_TEXTURE(n)
#define SC_CUBE(n)
#define CR_SHADOW(n)
#endif
#define SC_P(n) ___##n
#define CR_T(n) n.t
#define CR_S(n) n.s
#elif defined(pc)
#define SC_FIELD(n) float4 MP_##n;
#define CR_BOOL(n) bool4 MP_##n;
#define SC_TEXTURE(n)
#define SC_CUBE(n)
#define CR_SHADOW(n)
cbuffer MaterialParameters : register(b10)
{
#include "material_fields.hlsli"
#include "lighting_fields.hlsli"
};
#undef SC_FIELD
#undef CR_BOOL
#undef SC_TEXTURE
#undef SC_CUBE
#undef CR_SHADOW
#define SC_FIELD(n)
#define CR_BOOL(n)
#define CR_TEX_I(n,type,samplerType,slot) type<float4> MT_##n : register(t##slot); samplerType MS_##n : register(s##slot);
#define CR_TEX(n,type,samplerType,slot) CR_TEX_I(n,type,samplerType,slot)
#define SC_TEXTURE(n) CR_TEX(n,Texture2D,SamplerState,__COUNTER__)
#define SC_CUBE(n) CR_TEX(n,TextureCube,SamplerState,__COUNTER__)
#define CR_SHADOW(n) CR_TEX(n,Texture2D,SamplerComparisonState,__COUNTER__)
#define SC_P(n) MP_##n
#define CR_T(n) MT_##n
#define CR_S(n) MS_##n
#else
#include "register_defaults.hlsli"
#include "registers.hlsli"
#define SC_FIELD(n) float4 sc_##n PARAM_REGISTER_##n;
#define CR_BOOL(n) bool sc_##n PARAM_REGISTER_##n;
#define SC_TEXTURE(n) sampler2D sc_##n PARAM_REGISTER_##n;
#define SC_CUBE(n) samplerCUBE sc_##n PARAM_REGISTER_##n;
#define CR_SHADOW(n) SC_TEXTURE(n)
#define SC_P(n) sc_##n
#define CR_FLAG(n) sc_##n
#define SC_SAMPLE(n,u) tex2D(sc_##n,u)
#define SC_BIASED(n,u) SC_SAMPLE(n,u)
#define SC_LOD(n,u,l) texCUBElod(sc_##n,float4(u,l))

#endif
#include "material_fields.hlsli"
#include "lighting_fields.hlsli"
#undef SC_MAP
#undef SC_TEXTURE
#undef SC_CUBE
#undef CR_SHADOW
#undef SC_FIELD
#undef CR_BOOL

#ifdef pc
#define CR_FLAG(n) SC_P(n).x
#define SC_SAMPLE(n,u) CR_T(n).Sample(CR_S(n),u)
#define SC_BIASED(n,u) CR_T(n).SampleBias(CR_S(n),u,ps_global_mip_bias)
#define SC_LOD(n,u,l) CR_T(n).SampleLevel(CR_S(n),u,l)
#endif

#ifndef CR_SLOT_LightingPS
#define CR_SLOT_LightingPS
#endif
#ifndef CR_SLOT_LightmapCompressPS
#define CR_SLOT_LightmapCompressPS
#endif

float2 sc_uv(float2 uv,float4 tr)
{
#if bitmap_rotation
    float s,c;
    sincos(tr.x,s,c);
    float2 v = uv-tr.zw;
    return mul(float2x2(c,-s,s,c),v)*tr.y+tr.zw;
#else
    return uv*tr.xy+tr.zw;
#endif
}
#define SC_UV(n,u) sc_uv(u,SC_P(n##_xform))
#define SC_COLOR(n,u) SC_BIASED(n,SC_UV(n,u))
#define SC_READ(n,u) SC_SAMPLE(n,SC_UV(n,u))
static const float sc_detail_gain = 4.59479;
#include "albedo.hlsli"
#include "parallax.hlsli"
#include "bump_mapping.hlsli"
#include "alpha_test.hlsli"
#include "self_illumination.hlsli"
#include "envmap.hlsli"
#include "blend_mode.hlsli"
#endif
