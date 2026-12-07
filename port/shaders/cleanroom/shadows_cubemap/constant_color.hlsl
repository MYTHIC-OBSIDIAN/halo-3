//@generate world
#include "explicit_abi.hlsli"

#ifdef VERTEX_SHADER
float4 default_vs(MeshInput vertex) : SV_Position
{
    return project_point(vertex.coord);
}
#else
CrAccumOut default_ps(float4 position : SV_Position)
{
    return write_accumulation(float4(1, 1, 0, 0.3));
}
#endif
