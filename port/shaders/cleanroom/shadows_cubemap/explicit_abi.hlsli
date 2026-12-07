// System-value semantics for the two compiler generations.
#ifndef CR_EXPLICIT_ABI
#define CR_EXPLICIT_ABI
#ifndef pc
#define SV_Position POSITION
#define SV_Target COLOR
#define SV_Target0 COLOR0
#define SV_Target1 COLOR1
#define SV_Depth DEPTH
#endif
#include "explicit_registers.hlsli"

struct MeshInput
{
    float3 coord : POSITION;
    float2 uv : TEXCOORD0;
    float3 normal : NORMAL;
    float3 tangent : TANGENT;
    float3 bitangent : BINORMAL;
};

struct DebugInput
{
    float3 coord : POSITION;
    float4 tint : COLOR0;
};

#ifdef VERTEX_SHADER
float4 project_point(float3 coord)
{
    return mul(float4(coord, 1), View_Projection);
}

#ifdef pc
static const float3 camera_origin = View._m03_m13_m23;
#define transform_enabled true
#else
float3 camera_origin : register(c7);
bool transform_enabled : register(b0);
#endif
#endif

#ifdef PIXEL_SHADER
float3 target_gamma(float3 level)
{
#ifdef pc
    return level <= 0 ? 0 : sqrt(level);
#else
    return sqrt(level);
#endif
}

struct CrAccumOut
{
    float4 ldr : SV_Target0;
    float4 hdr : SV_Target1;
};

CrAccumOut write_accumulation(float4 rgba)
{
    CrAccumOut targets;
    targets.ldr = float4(rgba.rgb, rgba.a * g_exposure.w);
    targets.hdr = float4(rgba.rgb / g_exposure.y, rgba.a * g_exposure.z);
    if (LDR_gamma2)
        targets.ldr.rgb = target_gamma(targets.ldr.rgb);
    if (HDR_gamma2)
        targets.hdr.rgb = target_gamma(targets.hdr.rgb);
    return targets;
}

#ifdef pc
#define DECL_IMAGE(name, slot) \
    Texture2D<float4> LocalTexture_##name : register(t##slot); \
    SamplerState LocalSampler_##name : register(s##slot)
#define READ_IMAGE(name, uv) LocalTexture_##name.Sample(LocalSampler_##name, uv)
#else
#define DECL_IMAGE(name, slot) sampler2D name : register(s##slot)
#define READ_IMAGE(name, uv) tex2D(name, uv)
#endif
#endif
#endif
