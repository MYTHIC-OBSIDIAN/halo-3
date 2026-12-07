#include "cleanroom_abi.hlsli"

#ifdef CR_SCREEN_COLOR
CrScreenColorIn default_vs(CrScreenVertIn vertex)
{
    CrScreenColorIn pixel;
    pixel.pos = float4(vertex.pos, 1, 1);
    pixel.uv = vertex.uv;
    pixel.color = vertex.color;
    return pixel;
}
#else
CrScreenIn default_vs(CrScreenVertIn vertex)
{
    CrScreenIn pixel;
    pixel.pos = float4(vertex.pos, 1, 1);
    pixel.uv = vertex.uv;
    return pixel;
}
#endif
