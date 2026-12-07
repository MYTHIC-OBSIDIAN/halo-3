#ifndef CR_LIGHTING_RENDER_TARGET
#define CR_LIGHTING_RENDER_TARGET
#include "surface_globals.hlsli"

float3 cr_target_gamma(float3 rgb)
{
#ifdef pc
    return (rgb <= 0) ? 0 : sqrt(rgb);
#else
    return sqrt(rgb);
#endif
}

CrAccumOut cr_targets(float4 rgba, bool positive, bool useBlend)
{
    CrAccumOut targets;
#if category_blend_mode == 5
    if (useBlend) rgba.rgb *= rgba.a;
#endif
    if (positive) rgba.rgb = max(rgba.rgb,0);
    targets.ldr = float4(rgba.rgb, rgba.a * g_exposure.w);
    targets.hdr = float4(rgba.rgb / g_exposure.y, rgba.a * g_exposure.z);
#if category_blend_mode == 2 || category_blend_mode == 4
    if (useBlend)
    {
        targets.ldr = rgba * g_exposure.w;
        targets.hdr = rgba * g_exposure.z;
    }
#endif
    if (LDR_gamma2) targets.ldr.rgb = cr_target_gamma(targets.ldr.rgb);
    if (HDR_gamma2) targets.hdr.rgb = cr_target_gamma(targets.hdr.rgb);
    return targets;
}
#endif
