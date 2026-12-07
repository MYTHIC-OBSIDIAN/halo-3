//@generate screen
//@stages vs ps
#include "screen_vertex.hlsli"

#ifdef PIXEL_SHADER
float4 default_ps(CrScreenIn fragment) : SV_Target
{
    return float4(1, 0, 1, 0.5);
}
#endif
