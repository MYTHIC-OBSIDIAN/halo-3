#ifndef SC_ENVMAP_HLSLI
#define SC_ENVMAP_HLSLI
#if SC_ENV
// Pass the resulting bloom color to sc_targets when projecting a flat reflection.
float3 sc_environment(float3 reflection, float4 specular, float3 incident, inout float3 bloom)
{
#if category_environment_mapping == 1 || category_environment_mapping == 2
    reflection.y = -reflection.y;
    float floorLod = 0;
#ifdef pc
    float3 direction = normalize(reflection);
    float footprint = max(length(ddx(direction)), length(ddy(direction)));
    floorLod = 6 * sqrt(footprint) - 0.6f;
#endif
#if category_environment_mapping == 1
#ifdef SC_PORT_RETAIL
    float4 texel = SC_LOD(environment_map, reflection, max(0, floorLod));
#elif defined(pc)
    float4 texel = SC_SAMPLE(environment_map, reflection);
#else
    float4 texel = SC_LOD(environment_map, reflection, 0);
#endif
    return texel.rgb * specular.rgb * incident * SC_P(env_tint_color).rgb * texel.a;
#else
    float mip = max(floorLod, specular.w * SC_P(env_roughness_scale).x * 4);
    float4 nearProbe = SC_LOD(dynamic_environment_map_0, reflection, mip);
    float4 farProbe = SC_LOD(dynamic_environment_map_1, reflection, mip);
    float3 weight = dynamic_environment_blend.rgb;
    float3 radiance = nearProbe.rgb * nearProbe.a * 256 * weight + farProbe.rgb * farProbe.a * 256 * (1 - weight);
    return radiance * specular.rgb * SC_P(env_tint_color).rgb * incident;
#endif
#elif category_environment_mapping == 3
    float2 axes = float2(dot(reflection, SC_P(flat_envmap_matrix_x).xyz), dot(reflection, SC_P(flat_envmap_matrix_y).xyz));
    float depth = dot(reflection, SC_P(flat_envmap_matrix_z).xyz);
    float radius = sqrt(max((depth + 1) / max(SC_P(hemisphere_percentage).x, 1e-6f), 0.0f));
    float2 uv = (1 + axes * radius / sqrt(max(dot(axes, axes), 1e-12f))) * 0.5f;
    float3 radiance = SC_SAMPLE(flat_environment_map, uv).rgb;
    float luminance = dot(radiance, float3(0.299f, 0.587f, 0.114f));
    float4 threshold = SC_P(env_bloom_override);
    bloom = max(luminance - threshold.a, 0) * threshold.rgb * SC_P(env_bloom_override_intensity).x * g_exposure.x;
    return radiance * specular.rgb * SC_P(env_tint_color).rgb;
#else
    return 0;
#endif
}
#endif
#endif
