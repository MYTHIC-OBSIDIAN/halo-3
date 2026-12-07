//@generate debug
#include "explicit_abi.hlsli"

struct DebugRaster
{
    float4 position : SV_Position;
    float4 tint : COLOR0;
};

#ifdef VERTEX_SHADER
DebugRaster default_vs(DebugInput vertex)
{
    DebugRaster output;
    output.position = project_point(vertex.coord);
    output.tint = vertex.tint;
    return output;
}
#else
float4 default_ps(DebugRaster fragment) : SV_Target0
{
    float4 rgba = fragment.tint;
#ifndef pc
    rgba.a *= 1.0 / 32.0;
#endif
    if (LDR_gamma2)
        rgba.rgb = target_gamma(rgba.rgb);
    return rgba;
}
#endif
