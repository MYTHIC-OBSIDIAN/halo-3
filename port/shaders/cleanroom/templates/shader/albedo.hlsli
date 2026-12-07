#ifndef SC_ALBEDO_HLSLI
#define SC_ALBEDO_HLSLI
#if SC_ALBEDO
float4 sc_layer_mix(float4 first, float4 second, float weight)
{
    return (1 - weight) * first + weight * second;
}

float sc_black_point(float pivot, float detailAlpha)
{
    float midpoint = (pivot + 1) * 0.5f;
    float ramp = saturate((detailAlpha - pivot) / (midpoint - pivot));
    return midpoint * ramp + saturate(detailAlpha - midpoint);
}

float4 sc_material_color(float2 uv)
{
#if category_albedo == 2
    return SC_P(albedo_color);
#else
    float4 pigment = SC_COLOR(base_map, uv);
    float4 grain = SC_COLOR(detail_map, uv);
#if category_albedo == 0 || category_albedo == 8
#if category_albedo == 8
    float3 coverage = SC_COLOR(color_mask_map, uv).rgb;
    float4 neutral = float4(SC_P(neutral_gray).rgb, 1);
    float4 tint = ((1 - coverage.x) + coverage.x * SC_P(albedo_color) / neutral)
                * ((1 - coverage.y) + coverage.y * SC_P(albedo_color2) / neutral)
                * ((1 - coverage.z) + coverage.z * SC_P(albedo_color3) / neutral);
#else
    float4 tint = SC_P(albedo_color);
#endif
    return float4(pigment.rgb * (grain.rgb * sc_detail_gain), pigment.a * grain.a) * tint;
#elif category_albedo == 3 || category_albedo == 4
    float4 weights = SC_COLOR(change_color_map, uv);
    float3 tint = (1 - weights.x) + weights.x * SC_P(primary_change_color).rgb;
    tint *= (1 - weights.y) + weights.y * SC_P(secondary_change_color).rgb;
#if category_albedo == 4
    tint *= (1 - weights.z) + weights.z * SC_P(tertiary_change_color).rgb;
    tint *= (1 - weights.w) + weights.w * SC_P(quaternary_change_color).rgb;
#endif
    return float4(sc_detail_gain * pigment.rgb * grain.rgb * tint, pigment.a * grain.a);
#else
    float4 second = SC_COLOR(detail_map2, uv);
#if category_albedo == 7 || category_albedo == 9
    float3 rgb = pigment.rgb * (sc_detail_gain * sc_detail_gain) * grain.rgb * second.rgb;
#if category_albedo == 9
    float opacity = sc_black_point(pigment.a, grain.a * second.a);
#else
    float opacity = pigment.a * grain.a * second.a;
#endif
    return float4(rgb, opacity);
#else
#if category_albedo == 5
    float4 third = SC_COLOR(detail_map3, uv);
    float twice = 2 * pigment.a;
    grain = sc_layer_mix(grain, second, saturate(twice));
    grain = sc_layer_mix(grain, third, saturate(twice - 1));
#else
    grain = sc_layer_mix(grain, second, pigment.a);
#endif
#if category_albedo == 6
    float4 overlay = SC_COLOR(detail_map_overlay, uv);
    return float4(pigment.rgb * (sc_detail_gain * sc_detail_gain) * grain.rgb, grain.a) * overlay;
#else
    return float4(sc_detail_gain * pigment.rgb * grain.rgb, grain.a);
#endif
#endif
#endif
#endif
}

float4 sc_albedo(float2 uv, float3 normal)
{
    float4 color = sc_material_color(uv);
#if defined(pc) && !defined(SC_PORT_RETAIL)
    float4 tint = SC_P(debug_tint);
    color.rgb = lerp(color.rgb, tint.rgb, tint.a);
    if (p_shader_pc_albedo_lighting != 0)
    {
        float3 key = float3(0.68f, 0.48f, -0.6f);
        float3 fill = float3(-0.3f, -0.7f, -0.6f);
        float light = saturate(dot(normal, key)) * 1.2f + saturate(dot(normal, -key)) * 0.5f;
        light += saturate(dot(normal, fill)) * 0.7f;
        light += saturate(dot(normal, -fill)) * 0.4f;
        color.rgb *= light;
    }
#endif
    return color;
}
#endif
#endif
