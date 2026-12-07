//@generate chud_simple
//@stages vs ps

#define HUD_UNTILED
#include "widget.hlsli"
#ifdef PIXEL_SHADER
HUD_BLOCK(CHUDScreenFlashPS, 23)
    HUD_FIELD(float4, chud_screen_flash0_color, c34)
    HUD_FIELD(float4, chud_screen_flash0_data, c35)
    HUD_FIELD(float4, chud_screen_flash1_color, c36)
    HUD_FIELD(float4, chud_screen_flash1_data, c37)
    HUD_FIELD(float4, chud_screen_flash2_color, c38)
    HUD_FIELD(float4, chud_screen_flash2_data, c39)
    HUD_FIELD(float4, chud_screen_flash3_color, c40)
    HUD_FIELD(float4, chud_screen_flash3_data, c41)
    HUD_FIELD(float4, chud_screen_flash_center, c42)
HUD_END

float4 damageFlash(float2 uv, float4 spot, float4 tint)
{
    float dist = distance(uv, spot.xy);
    if (spot.z > 0)
    {
        float falloff = max(0, 1 - dist / spot.z);
        float weight = -0.5 * cos(falloff * 3.141592) + 0.5;
        float coverage = weight * tint.a + (1 - weight) * spot.w;
        float4 flash;
        flash.a = coverage;
        flash.rgb = tint.rgb * flash.a;
        return flash;
    }
    else
    {
        return 0;
    }
}

float4 default_ps(WidgetFragment f) : SV_Target
{
    float4 sum = damageFlash(f.uv, chud_screen_flash0_data, chud_screen_flash0_color)
               + damageFlash(f.uv, chud_screen_flash1_data, chud_screen_flash1_color)
               + damageFlash(f.uv, chud_screen_flash2_data, chud_screen_flash2_color)
               + damageFlash(f.uv, chud_screen_flash3_data, chud_screen_flash3_color);
    return sum * min(sum.a, 0.3) / max(sum.a, 0.0001);
}
#endif
