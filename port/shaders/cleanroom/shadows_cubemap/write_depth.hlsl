//@generate world
#include "explicit_abi.hlsli"

#ifdef VERTEX_SHADER
void default_vs(MeshInput vertex, out float4 clip_position : SV_Position, out float4 depth_position : TEXCOORD0)
{
    if (!transform_enabled)
        clip_position = 0;
    else
        clip_position = project_point(vertex.coord);
    depth_position = clip_position;
}
#elif defined(pc)
void default_ps()
{
}
#else
float4 default_ps(float2 raster : VPOS, float4 depth_position : TEXCOORD0) : SV_Target
{
    return float4(depth_position.zzz, 1);
}
#endif
