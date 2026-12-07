#include "explicit_abi.hlsli"

struct CrScreenIn
{
    float4 pos : SV_Position;
    float2 uv : TEXCOORD0;
};

#ifdef VERTEX_SHADER
struct CrScreenVertIn
{
    float2 pos : POSITION;
    float2 uv : TEXCOORD0;
    float4 color : COLOR0;
};

CrScreenIn default_vs(CrScreenVertIn vertex)
{
    CrScreenIn screen;
    screen.pos.xy = vertex.pos;
    screen.pos.zw = 1;
    screen.uv = vertex.uv;
    return screen;
}
#endif
