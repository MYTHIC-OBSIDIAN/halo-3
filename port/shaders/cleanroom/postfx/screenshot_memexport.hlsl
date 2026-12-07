//@generate screen
//@stages vs ps
#include "postfx.hlsli"

#ifdef PIXEL_SHADER
PF_TEXTURE(source_sampler, 0);
#ifdef pc
RWStructuredBuffer<uint> screenshot : register(u0);
PF_BUFFER(ScreenshotMemExportPS, 15)
{
    float4 vpos_to_pixel_xform, pixel_to_source_xform, export_info;
};
#else
PF_TEXTURE(background_sampler, 1);
float4 vpos_to_pixel_xform : register(c2);
float4 pixel_to_source_xform : register(c3);
float4 export_info : register(c4);
float4 export_stream_constant : register(c5);
#endif

float4 default_ps(QuadPixel pixel
#ifndef pc
    , float2 raster : VPOS
#endif
) : PF_TARGET
{
#ifdef pc
    float2 raster = pixel.position.xy;
#endif
    float2 address = raster * vpos_to_pixel_xform.xy + vpos_to_pixel_xform.zw;
    float2 sampleUV = address * pixel_to_source_xform.xy + pixel_to_source_xform.zw;
    float4 color = PF_VIEW_READ(source_sampler, 0, sampleUV);
#ifdef pc
    uint count, stride;
    screenshot.GetDimensions(count, stride);
    int index = int(address.y) * int(export_info.x) + int(address.x);
    if (all(address >= 0) && index >= 0 && index <= int(export_info.y) && uint(index) < count)
    {
        uint prior = screenshot[index];
        uint4 bgra = (uint4)round(saturate(color.bgra + ((prior >> uint4(0,8,16,24)) & 255) / 255.0) * 255);
        screenshot[index] = bgra.x | (bgra.y << 8) | (bgra.z << 16) | (bgra.w << 24);
    }
#else
    float4 prior;
    asm {
        tfetch2D prior, address, background_sampler, UnnormalizedTextureCoords=true, MinFilter=point, MagFilter=point, MipFilter=point, AnisoFilter=disabled
    };
    color = (color + prior).bgra;
    int index = min(address.y * export_info.x + address.x, export_info.y);
    const float4 addressLane = float4(0, 1, 0, 0);
    asm {
        alloc export=1
        mad eA, index, addressLane, export_stream_constant
        mov eM0, color
    };
#endif
    return color;
}
#endif
