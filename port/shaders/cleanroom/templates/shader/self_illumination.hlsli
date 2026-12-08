#ifndef SC_SELF_ILLUMINATION_HLSLI
#define SC_SELF_ILLUMINATION_HLSLI
#if SC_EMISSIVE
// From-diffuse transfers the surface color into the emissive contribution.
float3 sc_emission(float2 uv, inout float3 diffuse)
{
#if category_self_illumination == 0
    return 0;
#elif category_self_illumination == 3
    float edge = 1 - abs(SC_READ(noise_map_a, uv).r - SC_READ(noise_map_b, uv).r);
    float narrow = edge > 0 ? pow(edge, SC_P(thinness_sharp).x) : (SC_P(thinness_sharp).x <= 0 ? 1 : 0);
    float middle = edge > 0 ? pow(edge, SC_P(thinness_medium).x) : (SC_P(thinness_medium).x <= 0 ? 1 : 0);
    float broad = edge > 0 ? pow(edge, SC_P(thinness_wide).x) : (SC_P(thinness_wide).x <= 0 ? 1 : 0);
    float4 m = SC_P(color_medium), s = SC_P(color_sharp), w = SC_P(color_wide);
    float3 glow = m.rgb * m.a * (middle - narrow) + s.rgb * s.a * narrow + w.rgb * w.a * (broad - middle);
    return glow * SC_READ(alpha_mask_map, uv).a * SC_P(self_illum_intensity).x;
#elif category_self_illumination == 4
    float3 glow = diffuse * SC_P(self_illum_color).rgb * SC_P(self_illum_intensity).x;
    diffuse = 0;
    return glow;
#elif category_self_illumination == 6
    float4 dial = SC_READ(meter_map, uv);
    float3 display = SC_P(meter_value).x >= dial.a ? SC_P(meter_color_on).rgb : SC_P(meter_color_off).rgb;
    return dial.r >= 0.5f ? display : 0;
#else
    float4 emission = SC_READ(self_illum_map, uv);
#if category_self_illumination == 2
    float4 a = SC_P(channel_a), b = SC_P(channel_b), c = SC_P(channel_c);
    emission.rgb = emission.r * a.a * a.rgb + emission.g * b.a * b.rgb + emission.b * c.a * c.rgb;
#elif category_self_illumination == 7
    float lift = max(emission.g * 10 - 9, 0);
    float3 base = lift + (1 - lift) * diffuse;
    float mix = SC_P(primary_change_color_blend).x;
    float3 tint = mix * SC_P(primary_change_color).rgb + (1 - mix) * SC_P(self_illum_color).rgb;
    return base * tint * SC_P(self_illum_intensity).x * emission.rgb;
#else
#if category_self_illumination == 5
    emission *= SC_READ(self_illum_detail_map, uv) * sc_detail_gain;
#endif
    emission *= SC_P(self_illum_color);
#if category_self_illumination == 8
    return emission.rgb * (emission.a * SC_P(self_illum_intensity).x);
#endif
#endif
    return emission.rgb * SC_P(self_illum_intensity).x;
#endif
}
#endif
#endif
