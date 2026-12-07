//@generate chud_simple
//@stages vs ps
#include "widget.hlsli"
#ifdef PIXEL_SHADER
#include "color.hlsli"
#include "bitmap.hlsli"

float4 meterSample(float2 uv)
{
#ifdef pc
    float4 mask = HUD_READ(basemap_sampler, uv);
#else
    float4 mask;
    asm { tfetch2D mask, uv, basemap_sampler, MinFilter=point, MagFilter=point };
#endif
    float delta = 255 * mask.b - chud_scalar_output_ABCD.x;
    float4 base = chud_color_output_C;
    float2 complement = 1 - chud_scalar_output_ABCD.xy;
    float4 level = base * complement.y
                 + chud_color_output_D * chud_scalar_output_ABCD.y;
    level.a = mask.a * (chud_scalar_output_ABCD.w * complement.y
                      + chud_scalar_output_ABCD.z * chud_scalar_output_ABCD.y);
    if (delta < 0.5)
    {
        level.rgb = chud_color_output_A.rgb * mask.g + chud_color_output_B.rgb * (1 - mask.g);
        level.a = mask.a * chud_scalar_output_ABCD.z;
    }
    return level;
}

#define HUD_TAP_RADIUS 0.25
#include "meter_resolve.hlsli"
#endif
