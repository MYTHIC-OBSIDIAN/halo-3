float3 hgOverlay(float3 emission, float2 uv)
{
#if category_overlay == 4
    emission *= HG_MAP(overlay_multiply_map,uv).rgb;
#endif
#if category_overlay == 1
    emission += (overlay_tint.rgb * overlay_intensity) * HG_MAP(overlay_map,uv).rgb;
#elif category_overlay == 2 || category_overlay == 4
    float3 pattern = HG_MAP(overlay_map,uv).rgb * HG_MAP(overlay_detail_map,uv).rgb;
    emission += pattern * hgDetailGain * overlay_tint.rgb * overlay_intensity;
#elif category_overlay == 3
    emission *= HG_MAP(overlay_map,uv).rgb * overlay_tint.rgb * overlay_intensity;
#endif
    return emission;
}

float3 hgEdgeFade(float3 color, float cosine)
{
#if category_edge_fade
    float facing = abs(cosine);
    float center = facing > 0 ? pow(facing, edge_fade_power) : (edge_fade_power <= 0 ? 1 : 0);
    color *= lerp(edge_fade_edge_tint, edge_fade_center_tint, center);
#endif
    return color;
}
