#include "explicit_abi.hlsli"

#ifdef VERTEX_SHADER
#ifdef pc
VK_SLOT(15) cbuffer VertexCompressionVS
{
    float4 Position_Compression_Scale;
    float4 Position_Compression_Offset;
    float4 UV_Compression_Scale_Offset;
};
cbuffer SkinningVS : register(b12) { float4 Nodes[70][3]; };
#else
float4 Position_Compression_Scale : register(c12);
float4 Position_Compression_Offset : register(c13);
float4 UV_Compression_Scale_Offset : register(c14);
float4 Nodes[70][3] : register(c16);
#endif

float3 unpack_position(float3 coord)
{
    return coord * Position_Compression_Scale.xyz + Position_Compression_Offset.xyz;
}

float3 row_transform(float4 coord, float4 rows[3])
{
    return float3(dot(coord, rows[0]), dot(coord, rows[1]), dot(coord, rows[2]));
}

float4 project_volume(float3 coord)
{
    if (transform_enabled)
    {
        float4 local = float4(unpack_position(coord), 1);
        coord = float3(dot(local, Nodes[0][0]), dot(local, Nodes[0][1]), dot(local, Nodes[0][2]));
    }
    if (transform_enabled)
        return project_point(coord);
    return 0;
}
#endif
