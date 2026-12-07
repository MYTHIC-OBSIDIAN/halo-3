//@generate debug
#include "explicit_abi.hlsli"

struct DebugOverlay
{
    float4 position : SV_Position;
    float3 rgb : COLOR0;
};

#ifdef VERTEX_SHADER
DebugOverlay default_vs(DebugInput vertex)
{
    DebugOverlay output;
    output.position = float4(vertex.coord.xy, 1, 1);
    output.rgb = vertex.tint.rgb;
    return output;
}
#else
#ifdef pc
VK_SLOT(20) cbuffer Debug2DPS { float4 fill_color; };
#else
float4 fill_color : register(c1);
#endif

float4 default_ps(DebugOverlay fragment) : SV_Target
{
    return float4(fragment.rgb * fill_color.x, 1);
}
#endif
