//@generate screen
//@stages vs ps
#include "displacement_common.hlsli"

#ifdef PIXEL_SHADER
float4 default_ps(QuadPixel pixel PF_RASTER_ARG) : PF_TARGET
{
    float2 offset = ps_displacement_screen_constants.zw * distortionVector(pixel.uv);
    clip(dot(offset, offset) > 0.0 ? 1.0 : -1.0);
#ifdef SC_PORT_RETAIL
    float2 uv = (floor(pixel.position.xy) + 0.5) * ps_displacement_screen_constants.xy;
    float2 lookup = clamp(uv + offset, window_bounds.xy, window_bounds.zw);
#elif defined(pc)
    float2 lookup = pf_view_uv(pixel.uv + offset);
#else
    float2 uv = (raster + 0.5) * ps_displacement_screen_constants.xy;
    float2 lookup = clamp(uv + offset, window_bounds.xy, window_bounds.zw);
#endif
    return PF_READ(ldr_buffer, lookup);
}
#endif
