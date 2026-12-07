//@generate tiny_position_only
#include "mesh_transform.hlsli"

#ifdef VERTEX_SHADER
float4 default_vs(float3 coord : POSITION0) : SV_Position
{
    return project_volume(coord);
}
#elif defined(pc)
void default_ps(float4 raster : SV_Position)
{
    // Depth is produced by the rasterizer.
}
#else
float4 shadow_color : register(c1);

CrAccumOut default_ps(float2 raster : VPOS)
{
    return write_accumulation(shadow_color);
}
#endif
