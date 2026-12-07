// Initialize a color attachment in the consuming rendering instance. The
// fragment coordinate addresses exactly one source texel, including alpha.
// attachment_load_spirv.h contains the output of dxc -spirv -O3
// -fspv-target-env=vulkan1.3 -E main. Build vs_6_0 with VERTEX=1 and ps_6_0
// with each combination of OUTPUT=SV_Target{0,1} and MODE={0,1,2}.
#include "pwl_curve.hlsli"

#ifdef VERTEX
float4 main(uint id : SV_VertexID) : SV_Position
{
    return float4((id & 1) * 4.0 - 1.0, (id >> 1) * 4.0 - 1.0, 0, 1);
}
#else
[[vk::binding(0, 0)]] Texture2D<float4> source;
float4 main(float4 position : SV_Position) : OUTPUT
{
    float4 c = source.Load(int3(uint2(position.xy), 0));
#if MODE == 1
    c.rgb = float3(pwl_to_linear(c.r), pwl_to_linear(c.g), pwl_to_linear(c.b));
#elif MODE == 2
    c.rgb = float3(linear_to_pwl(c.r), linear_to_pwl(c.g), linear_to_pwl(c.b));
#endif
    return c;
}
#endif
