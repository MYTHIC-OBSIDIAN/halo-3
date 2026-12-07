//@generate world
//@generate rigid
#include "explicit_abi.hlsli"

struct MapRaster
{
    float4 clip_position : SV_Position;
    float3 map_position : POSITION2;
    float3 tint : COLOR0;
};

#ifdef VERTEX_SHADER
#ifdef pc
VK_SLOT(20) cbuffer OverheadMapGeometryVS
{
    float4 map_override;
    float4 map_transform1;
    float4 map_transform2;
    float4 map_transform3;
};
#else
float4 map_override : register(c19);
float4 map_transform1 : register(c20);
float4 map_transform2 : register(c21);
float4 map_transform3 : register(c22);
#endif

MapRaster default_vs(MeshInput vertex)
{
    float4 local = float4(vertex.coord, 1);
    float3 world = float3(dot(local, map_transform1), dot(local, map_transform2), dot(local, map_transform3));
    MapRaster result;
    result.map_position = vertex.coord;
    result.clip_position = project_point(world);
#ifdef pc
    if (map_override.w > 0)
        result.tint = map_override.rgb;
    else
#else
    if (map_override.w <= 0)
#endif
    {
        if (dot(float3(0, 0, 1), vertex.normal) > 0.8)
            result.tint = float3(0.072, 0.056, 0);
        else
            result.tint = float3(0.004, 0.004, 0.012);
    }
#ifndef pc
    else
        result.tint = map_override.rgb;
#endif
    return result;
}
#else
#ifdef pc
VK_SLOT(21) cbuffer OverheadMapGeometryPS
{
    float4 map_sphere;
    float4 blend_factor;
};
#else
float4 map_sphere : register(c23);
float4 blend_factor : register(c24);
#endif

float4 default_ps(MapRaster fragment) : SV_Target
{
    float radius = distance(map_sphere.xyz, fragment.map_position);
    const float unity = 1;
    float4 rgba = float4(fragment.tint, unity);
    if (radius > map_sphere.w)
        rgba.rgb = 0;
    else
    {
        float rim = max(5 * (radius / map_sphere.w - 0.8), 0);
        float gain = unity + 40 * pow(rim, 2);
        rgba.rgb = (rgba.rgb * gain) * blend_factor.x;
    }
    return rgba;
}
#endif
