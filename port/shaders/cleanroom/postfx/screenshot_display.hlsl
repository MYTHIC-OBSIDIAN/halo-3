//@generate screen
//@stages vs ps
#include "postfx.hlsli"

#ifdef PIXEL_SHADER
#ifdef pc
PF_BUFFER(ScreenshotDisplayPS, 15) { float4 swap_color_channels; };
PF_BUFFER(CropPS, 16) { float4 texcoord_xform, crop_bounds; };
#else
float4 texcoord_xform : register(c3);
float4 crop_bounds : register(c4);
float4 swap_color_channels : register(c5);
#endif
PF_TEXTURE(source_sampler, 0);

float4 default_ps(QuadPixel pixel) : PF_TARGET
{
    float2 p = pf_transform(pixel.uv, texcoord_xform);
    float3 src = PF_VIEW_READ(source_sampler, 0, p).rgb;
    float inside = step(crop_bounds.x, p.x) * step(p.x, crop_bounds.z);
    inside *= step(crop_bounds.y, p.y);
    inside *= step(p.y, crop_bounds.w);
    float3 remapped = pow(src.bgr, swap_color_channels.w);
    return float4(lerp(src, remapped, swap_color_channels.x), 0.03125) * inside;
}
#endif
