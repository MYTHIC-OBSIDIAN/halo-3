#ifndef CLEANROOM_DISPLACEMENT_COMMON_HLSLI
#define CLEANROOM_DISPLACEMENT_COMMON_HLSLI

#include "postfx.hlsli"
#ifdef PIXEL_SHADER
PF_TEXTURE(displacement_sampler, 0);
PF_TEXTURE(ldr_buffer, 1);

#ifdef pc
PF_BUFFER(DisplacementPS, 20)
{
    float4 ps_displacement_screen_constants;
    float4x4 ps_displacement_previous_view_projection, ps_displacement_screen_to_world;
#ifdef SC_PORT_RETAIL
    float4 window_bounds;
#endif
};
#ifdef SC_PORT_RETAIL
static const float neutralDistortion = 32768.0 / 65535.0;
#else
static const float neutralDistortion = 128.0 / 255.0;
#endif
#define PF_RASTER_ARG
#define PF_FRAME_UV(uv) pf_view_uv(uv)
#else
#define ps_displacement_screen_constants screen_constants
#define ps_displacement_previous_view_projection previous_view_projection
#define ps_displacement_screen_to_world screen_to_world
float4 ps_displacement_screen_constants : register(c203);
float4 window_bounds : register(c204);
float4x4 ps_displacement_previous_view_projection : register(c164);
float4x4 ps_displacement_screen_to_world : register(c168);
static const float neutralDistortion = 32768.0 / 65535.0;
#define PF_RASTER_ARG , float2 raster : VPOS
#define PF_FRAME_UV(uv) (uv)
#endif

float2 distortionVector(float2 uv)
{
    return PF_READ(displacement_sampler, uv).rg - neutralDistortion;
}
#endif
#endif
