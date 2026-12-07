#ifndef CR_LIGHTING_VERTEX_TYPES
#define CR_LIGHTING_VERTEX_TYPES
#include "passes.hlsli"

// Rigid and world streams share elements. Skin weights follow the tangent frame.
#define CR_FMT_s_world_vertex 0
#define CR_FMT_s_rigid_vertex 1
#define CR_FMT_s_skinned_vertex 2
#define CR_FMT_s_flat_world_vertex 3
#define CR_FMT_s_flat_rigid_vertex 4
#define CR_FMT_s_flat_skinned_vertex 5
#define CR_FORMAT CR_JOIN(CR_FMT_,vertex_type)
struct CrMeshVertex
{
    float3 location : POSITION0;
    float2 uv : TEXCOORD0;
    float3 n : NORMAL0;
    float3 t : TANGENT0;
    float3 b : BINORMAL0;
#if CR_FORMAT == 2 || CR_FORMAT == 5
#ifdef pc
    uint4 joints : BLENDINDICES0;
#else
    float4 joints : BLENDINDICES0;
#endif
    float4 weights : BLENDWEIGHT0;
#endif
};

// The static passes use distinct interpolator layouts on the two platforms.
struct CrLightingVaryings
{
    float4 position : CR_POSITION;
#if CR_PASS == 9 || CR_PASS == 17
#ifdef pc
    float4 clipA : SV_ClipDistance0;
    float2 clipB : SV_ClipDistance1;
#endif
#else
    CR_CLIP
#endif
#if CR_PASS == 12
    float4 uv : TEXCOORD1;
    float4 distortion : TEXCOORD0;
#elif CR_PASS == 13
    float2 chart : TEXCOORD0;
    float3 n : TEXCOORD1;
    float2 uv : TEXCOORD2;
    float3 t : TEXCOORD3;
    float3 b : TEXCOORD4;
    float3 toEye : TEXCOORD5;
#elif CR_PASS == 1 || CR_PASS == 2 || CR_PASS == 9 || CR_PASS == 17
#if CR_PASS < 3
    float2 uv : TEXCOORD0;
#ifdef pc
    float4 n : TEXCOORD1;
#else
    float3 n : TEXCOORD1;
#endif
#else
    CR_UVZ uv : TEXCOORD0;
    float3 n : TEXCOORD1;
#endif
    float3 b : TEXCOORD2;
    float3 t : TEXCOORD3;
    float3 toEye : TEXCOORD4;
#if CR_PASS > 2
    float4 shadow : TEXCOORD5;
#endif
#elif CR_PASS == 4
#ifdef pc
    float4 uv : TEXCOORD0;
#else
    float2 uv : TEXCOORD0;
#endif
    float3 toEye : TEXCOORD1;
    float3 t : TEXCOORD2;
#ifdef pc
    float4 n : TEXCOORD3;
#else
    float3 n : TEXCOORD3;
#endif
    float3 b : TEXCOORD4;
    float4 red : TEXCOORD5;
    float4 green : TEXCOORD6;
    float4 blue : TEXCOORD7;
    float3 sun : TEXCOORD8;
#ifdef pc
    float4 trans : COLOR0;
#else
    float3 trans : COLOR0;
    float3 haze : COLOR1;
#endif
#else
#if CR_PASS == 5
#ifdef pc
    float4 uv : TEXCOORD0;
#else
    float3 uv : TEXCOORD0;
#endif
#else
    CR_UVZ uv : TEXCOORD0;
#endif
#if CR_PASS == 14
    float3 color : TEXCOORD1;
    float3 toEye : TEXCOORD2;
#endif
    float3 n : TEXCOORD3;
    float3 b : TEXCOORD4;
    float3 t : TEXCOORD5;
#if CR_PASS == 3
#ifdef pc
    float4 chart : TEXCOORD6;
#else
    float2 chart : TEXCOORD6_centroid;
#endif
    float3 toEye : TEXCOORD7;
#elif CR_PASS != 14
    float3 toEye : TEXCOORD6;
#if CR_PASS >= 6 && CR_PASS <= 8
    float4 transfer : TEXCOORD7;
#endif
#endif
    float3 trans : COLOR0;
    float3 haze : COLOR1;
#endif
};
#endif
