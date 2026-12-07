//@generate screen
//@stages vs ps
#include "postfx.hlsli"

#ifdef PIXEL_SHADER
#include "postprocess_constants.hlsli"
PF_TEXTURE(source_sampler, 0);
#ifdef pc
#ifndef SC_PORT_RETAIL
Texture2D<uint2> stencil_texture : register(t1);
static const float2 firstPixel = ps_global_viewport_top_left_pixel + 0.5;
static const float2 lastPixel = ps_global_viewport_top_left_pixel + ps_global_viewport_res - 0.5;
#else
PF_TEXTURE(stencil_sampler, 1);
#endif
PF_OFFSET_READER(scopeDepth, source_sampler, 0)
#else
PF_TEXTURE(stencil_sampler, 1);
float4 scopeDepth(float2 uv, int2 delta)
{
    float4 value;
    float dx = delta.x, dy = delta.y;
    asm { tfetch2D value, uv, source_sampler, OffsetX=dx, OffsetY=dy };
    return value;
}
#endif

float4 default_ps(QuadPixel pixel) : PF_TARGET
{
    float2 uv = pixel.uv;
    float3 above = float3(scopeDepth(uv, int2(-1, -1)).r,
                          scopeDepth(uv, int2( 0, -1)).r,
                          scopeDepth(uv, int2( 1, -1)).r);
    float3 middle = float3(scopeDepth(uv, int2(-1, 0)).r,
                           scopeDepth(uv, int2( 0, 0)).r,
                           scopeDepth(uv, int2( 1, 0)).r);
    float2 below = float2(scopeDepth(uv, int2(-1, 1)).r,
                          scopeDepth(uv, int2( 0, 1)).r);

    float4 dx = float4(above.yz - above.xy, middle.yz - middle.xy);
    dx *= dx;
    float4 dy = float4(middle.xy - above.xy, below - middle.xy);
    dy *= dy;
    float edges = dot(saturate(sqrt(dx + dy)), 1);
#if defined(pc) && !defined(SC_PORT_RETAIL)
    float2 origin = ps_global_viewport_top_left_pixel;
    float2 extent = ps_global_viewport_res;
    float2 coord = clamp(origin + pixel.uv * extent, firstPixel, lastPixel);
    uint2 channels = stencil_texture.Load(int3(coord, 0));
#ifdef durango
    float mask = channels.x / 255.0;
#else
    float mask = channels.y / 255.0;
#endif
#else
    float mask = PF_READ(stencil_sampler, pixel.uv).b;
#endif
    float marked = step(64.0 / 255.0, mask);
    return ps_postprocess_scale * float4(edges, marked, 0, 0);
}
#endif
