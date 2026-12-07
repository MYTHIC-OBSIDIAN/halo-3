#ifndef SC_BLEND_MODE_HLSLI
#define SC_BLEND_MODE_HLSLI
float sc_blend_alpha(float coverage, float materialAlpha)
{
#if category_blend_mode == 0
    return coverage;
#elif category_blend_mode == 1
    return 0;
#elif SC_MULTIPLY
    return 1;
#else
    return materialAlpha;
#endif
}

float3 sc_gamma2(float3 linearColor)
{
#ifdef pc
    return linearColor <= 0 ? 0 : sqrt(linearColor);
#else
    return sqrt(linearColor);
#endif
}

CrAccumOut sc_targets(float4 color, bool clampColor, bool useMaterialBlend, float3 bloom, bool overrideBloom)
{
    CrAccumOut pair;
#if category_blend_mode == 5
    if (useMaterialBlend)
        color.rgb *= color.a;
#endif
    if (clampColor)
        color.rgb = max(color.rgb, 0);
#if SC_MULTIPLY
    if (useMaterialBlend)
    {
        pair.ldr = color * g_exposure.w;
        pair.hdr = float4(overrideBloom ? bloom : color.rgb, color.a) * g_exposure.z;
    }
    else
#endif
    {
        pair.ldr.rgb = color.rgb;
        pair.ldr.a = color.a * g_exposure.w;
        pair.hdr.rgb = overrideBloom ? bloom : color.rgb / g_exposure.y;
        pair.hdr.a = color.a * g_exposure.z;
    }
    if (LDR_gamma2)
        pair.ldr.rgb = sc_gamma2(pair.ldr.rgb);
    if (HDR_gamma2)
        pair.hdr.rgb = sc_gamma2(pair.hdr.rgb);
    return pair;
}

CrAccumOut sc_surface_targets(float4 color, bool positive, bool useMaterialBlend)
{
#if category_environment_mapping == 3 && !SC_ENV && SC_PASS != 1 && !SC_DYNAMIC && SC_PASS != 10
    return sc_targets(color, positive, useMaterialBlend, SC_P(env_bloom_override_output).rgb, true);
#else
    return sc_targets(color, positive, useMaterialBlend, 0, false);
#endif
}
#endif
