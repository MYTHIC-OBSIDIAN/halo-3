#ifndef HUD_BITMAP_HLSLI
#define HUD_BITMAP_HLSLI
#include "bindings.hlsli"

HUD_TEXTURE(basemap_sampler, 0);

#ifdef SC_PORT_RETAIL
SamplerState LinearSampler_basemap_sampler : register(s16);
#endif

float4 linearBitmap(float2 uv)
{
#ifdef SC_PORT_RETAIL
    return LocalTexture_basemap_sampler.Sample(LinearSampler_basemap_sampler, uv);
#elif defined(pc)
    return HUD_READ(basemap_sampler, uv);
#else
    float4 texel;
    asm { tfetch2D texel, uv, basemap_sampler, MinFilter=linear, MagFilter=linear };
    return texel;
#endif
}

float4 footprint(float2 uv)
{
#ifdef pc
    return float4(ddx(uv.x), ddy(uv.x), ddx(uv.y), ddy(uv.y));
#else
    float4 derivatives;
    asm { getGradients derivatives, uv, basemap_sampler };
    return derivatives;
#endif
}

float2 tapLocation(float2 uv, float4 derivatives, float2 offset)
{
    return (uv + derivatives.xz * offset.x) + derivatives.yw * offset.y;
}

// Visit the four coverage samples in the accumulation order used by the HUD.
#define HUD_QUAD(dest, sampleFn, uv, radius) \
{ \
    float4 grad = footprint(uv); \
    dest = 0; \
    dest += sampleFn(tapLocation(uv, grad, float2(-(radius), (radius)))); \
    dest += sampleFn(tapLocation(uv, grad, float2(-(radius), -(radius)))); \
    dest += sampleFn(tapLocation(uv, grad, float2((radius), -(radius)))); \
    dest += sampleFn(tapLocation(uv, grad, float2((radius), (radius)))); \
    dest /= 4; \
}

float4 filteredBitmap(float2 uv)
{
#if defined(pc) && !defined(SC_PORT_RETAIL)
    return linearBitmap(uv);
#else
    float4 bitmap;
    HUD_QUAD(bitmap, linearBitmap, uv, 2.0 / 9.0)
    return bitmap;
#endif
}
#endif
