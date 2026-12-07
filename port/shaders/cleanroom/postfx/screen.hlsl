//@generate screen
//@stages vs ps
#define PF_CUSTOM_VS
#include "postfx.hlsli"

struct TintedQuad
{
    float4 position : PF_POSITION;
    float2 uv : TEXCOORD0;
    float3 tint : COLOR0;
};

TintedQuad default_vs(QuadVertex vertex)
{
    TintedQuad pixel;
    pixel.position = float4(vertex.xy, 0.5, 0.5);
    pixel.uv = vertex.uv;
    pixel.tint = vertex.tint.rgb;
    return pixel;
}

float4 default_ps(TintedQuad pixel) : PF_TARGET
{
    return 1;
}
