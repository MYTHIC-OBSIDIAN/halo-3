//@generate world
//@stages vs ps

#include "bindings.hlsli"
struct EmblemMesh
{
    float3 xyz : POSITION;
    float2 uv : TEXCOORD0;
    float3 n : NORMAL;
    float3 t : TANGENT;
    float3 b : BINORMAL;
};

#ifdef VERTEX_SHADER
struct EmblemFragment
{
    float4 clipPosition : SV_Position;
    float2 uv : TEXCOORD0;
    float4 white : COLOR;
};

EmblemFragment default_vs(EmblemMesh v)
{
    EmblemFragment f;
    f.uv = v.uv;
    f.clipPosition = float4(v.xyz, 1);
    f.white = 1;
    return f;
}
#else
#include "emblem.hlsli"
#define HUD_EXPOSURE_BINDING 9
#define HUD_MISC_BINDING 13
#include "color.hlsli"

HudTarget default_ps(EmblemMesh f)
{
    return encodeLdr(emblemAt(f.uv));
}
#endif
