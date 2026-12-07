// Each layout supplies the packed PC row and the retail Xenos register.
#define WT_FIRST(a,b) a
#define WT_SECOND(a,b) b
#ifdef pc
#define WT_P(n,r) float4 MP_##n : packoffset(WT_FIRST r);
#define WT_BOOL(n,r) bool4 MP_##n : packoffset(WT_FIRST r);
#else
#define WT_P(n,r) float4 MP_##n : register(WT_SECOND r);
#define WT_BOOL(n,r) bool MP_##n : register(WT_SECOND r);
#endif
#define WT_T2(n,r)
#define WT_CUBE(n,r)
#define WT_ARRAY(n,r)
#define WT_SHADOW(n,r)

#ifdef pc
cbuffer MaterialParameters : register(b10)
{
#endif
#ifdef WT_WATER
#include "water_registers.hlsli"
#else
#include "terrain_registers.hlsli"
#endif
#ifdef pc
};
#endif

#undef WT_P
#undef WT_BOOL
#undef WT_T2
#undef WT_CUBE
#undef WT_ARRAY
#undef WT_SHADOW
#define WT_P(n,r)
#define WT_BOOL(n,r)

#ifdef pc
#define WT_RES(n,r,tex,samp) tex<float4> MT_##n : register(WT_JOIN(t,WT_FIRST r)); samp MS_##n : register(WT_JOIN(s,WT_FIRST r));
#define WT_T2(n,r) WT_RES(n,r,Texture2D,SamplerState)
#define WT_ARRAY(n,r) WT_RES(n,r,Texture2DArray,SamplerState)
#define WT_CUBE(n,r) WT_RES(n,r,TextureCube,SamplerState)
#define WT_SHADOW(n,r) WT_RES(n,r,Texture2D,SamplerComparisonState)
#define WT_SAMPLE(n,uv) MT_##n.SampleBias(MS_##n,uv,ps_global_mip_bias)
#define WT_PLAIN(n,uv) MT_##n.Sample(MS_##n,uv)
#define WT_CUBE_LOD(n,uv,lod) MT_##n.SampleLevel(MS_##n,uv,lod)
#else
#define WT_T2(n,r) sampler2D MT_##n : register(WT_JOIN(s,WT_SECOND r));
#define WT_ARRAY(n,r) sampler3D MT_##n : register(WT_JOIN(s,WT_SECOND r));
#define WT_CUBE(n,r) samplerCUBE MT_##n : register(WT_JOIN(s,WT_SECOND r));
#define WT_SHADOW(n,r) WT_T2(n,r)
#define WT_SAMPLE(n,uv) tex2D(MT_##n,uv)
#define WT_PLAIN(n,uv) tex2D(MT_##n,uv)
#define WT_CUBE_LOD(n,uv,lod) texCUBElod(MT_##n,float4(uv,lod))
#endif
#ifdef WT_WATER
#include "water_registers.hlsli"
#else
#include "terrain_registers.hlsli"
#endif
