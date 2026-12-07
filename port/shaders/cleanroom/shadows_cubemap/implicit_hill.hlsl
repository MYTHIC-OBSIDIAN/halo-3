//@generate implicit_vertex
#include "explicit_abi.hlsli"

struct HillRaster
{
    float4 clip_position : SV_Position;
#ifdef pc
    float clip_distance : SV_ClipDistance;
#endif
    float3 uv_light : TEXCOORD0;
    float3 normal : TEXCOORD3;
    float3 bitangent : TEXCOORD4;
    float3 tangent : TEXCOORD5;
    float3 to_eye : TEXCOORD6;
    float3 tint : COLOR0;
    float3 fog : COLOR1;
};

#ifdef VERTEX_SHADER
#ifdef pc
VK_SLOT(20) cbuffer ImplicitHillVS
{
    float4 implicit_color;
    float4 implicit_z_scales;
    float4 implicit_transform1;
    float4 implicit_transform2;
    float4 implicit_transform3;
    bool implicit_use_zscales;
};
#else
float4 implicit_color : register(c20);
float4 implicit_z_scales : register(c23);
float4 implicit_transform1 : register(c24);
float4 implicit_transform2 : register(c25);
float4 implicit_transform3 : register(c26);
bool implicit_use_zscales : register(b7);
#endif

HillRaster default_vs(float3 coord : POSITION, float2 uv : TEXCOORD0)
{
    if (implicit_use_zscales)
    {
        float height = implicit_z_scales.x + coord.z * implicit_z_scales.z;
        float width = implicit_z_scales.y + coord.z * implicit_z_scales.w;
        coord = float3(coord.xy * width, height);
    }
    float4 local = float4(coord, 1);
    float4 world = 1;
    world.xyz = float3(dot(local, implicit_transform1), dot(local, implicit_transform2), dot(local, implicit_transform3));
    HillRaster result;
    result.clip_position = mul(world, View_Projection);
    result.uv_light = float3(uv, 1);
    const float3x3 basis = { 1, 0, 0, 0, 1, 0, 0, 0, 1 };
    result.tangent = basis[0];
    result.bitangent = basis[1];
    result.normal = basis[2];
    result.to_eye = camera_origin - world.xyz;
    result.tint = implicit_color.rgb * (1 - exp(-dot(result.to_eye, result.to_eye * 0.1)));
    result.fog = 0;
#ifdef pc
    result.clip_distance = dot(result.clip_position, v_clip_plane);
#endif
    return result;
}
#else
CrAccumOut default_ps(HillRaster fragment)
{
    return write_accumulation(float4(1, 1, 1, 0));
}
#endif
