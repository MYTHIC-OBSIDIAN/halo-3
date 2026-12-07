#ifndef HUD_COLOR_HLSLI
#define HUD_COLOR_HLSLI
#include "display.hlsli"

HUD_BLOCK(CHUDPS, 21)
    HUD_FIELD(float4, chud_color_output_A, c24)
    HUD_FIELD(float4, chud_color_output_B, c25)
    HUD_FIELD(float4, chud_color_output_C, c26)
    HUD_FIELD(float4, chud_color_output_D, c27)
    HUD_FIELD(float4, chud_color_output_E, c28)
    HUD_FIELD(float4, chud_color_output_F, c29)
    HUD_FIELD(float4, chud_scalar_output_ABCD, c30)
    HUD_FIELD(float4, chud_scalar_output_EF, c31)
    HUD_FIELD(float4, chud_texture_bounds, c32)
    HUD_FIELD(float4, chud_savedfilm_chap1, c33)
    HUD_FIELD(float4, chud_savedfilm_chap2, c34)
    HUD_FIELD(float4, chud_savedfilm_chap3, c35)
    HUD_FIELD(float4, chud_savedfilm_data, c36)
    HUD_FIELD(bool, chud_cortana_pixel, b7)
    HUD_FIELD(bool, chud_comp_colorize_enabled, b8)
HUD_END

struct HudTarget
{
    float4 rgba : SV_Target;
};

HudTarget encodeLdr(float4 rgba)
{
    rgba.a *= g_exposure.w;
    if (LDR_gamma2)
    {
#ifdef pc
        rgba.rgb = rgba.rgb <= 0 ? 0 : sqrt(rgba.rgb);
#else
        rgba.rgb = sqrt(rgba.rgb);
#endif
    }
    HudTarget target = {rgba};
    return target;
}

HudTarget hudOutput(float4 rgba)
{
#if defined(HUD_ENCODE_FIRST) && !defined(pc)
    if (!chud_cortana_pixel)
        return encodeLdr(rgba);
    HudTarget raw = {rgba};
    return raw;
#else
    if (chud_cortana_pixel)
    {
        HudTarget target = {rgba};
        return target;
    }
    else
    {
        return encodeLdr(rgba);
    }
#endif
}

float4 withHudOpacity(float4 rgba)
{
    rgba.a *= chud_scalar_output_EF.w;
    return rgba;
}

#endif
