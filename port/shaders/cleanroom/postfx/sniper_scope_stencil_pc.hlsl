//@generate screen
//@stages vs ps
#include "postfx.hlsli"
#ifdef PIXEL_SHADER
#include "postprocess_constants.hlsli"

float4 default_ps(QuadPixel pixel) : PF_TARGET
{
    return ps_postprocess_scale * float4(0, 1, 0, 1);
}
#endif
