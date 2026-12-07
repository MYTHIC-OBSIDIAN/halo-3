#ifdef pc
float shadowVisibility(float3 projected)
{
    float sum = 0;
#if CR_PASS == 17
    // The cinematic kernel omits the four corner footprints.
    [unroll]
    for (int y = 0; y < 4; ++y)
    {
        [unroll]
        for (int x = 0; x < 4; ++x)
        {
            if ((x == 0 || x == 3) && (y == 0 || y == 3)) continue;
            float2 uv = projected.xy + (float2(x, y) - 1.5) / 512;
            sum += MT_shadow_depth_map_1.SampleCmp(MS_shadow_depth_map_1, uv, projected.z);
        }
    }
    return sum / 12;
#else
    [unroll]
    for (int y = 0; y < 2; ++y)
    {
        [unroll]
        for (int x = 0; x < 2; ++x)
            sum += MT_shadow_depth_map_1.SampleCmp(MS_shadow_depth_map_1, projected.xy + (float2(x, y) - 0.5) / 512, projected.z);
    }
    return sum * 0.25;
#endif
}
#else
float shadowTap(float3 projected, float dx, float dy)
{
    float4 texel;
    asm { tfetch2D texel, projected.xy, shadow_depth_map_1, MinFilter = point, MagFilter = point, OffsetX = dx, OffsetY = dy };
    return step(projected.z, texel.r);
}

float shadowVisibility(float3 projected)
{
    float total = 0;
#if CR_PASS == 17
    float4 weights;
    asm { getWeights2D weights.xy, projected.xy, shadow_depth_map_1, MagFilter = linear, MinFilter = linear };
    [unroll]
    for (int y = 0; y < 4; ++y)
    {
        float v = y == 0 ? 1 - weights.y : (y == 3 ? weights.y : 1);
        [unroll]
        for (int x = 0; x < 4; ++x)
        {
            float u = x == 0 ? 1 - weights.x : (x == 3 ? weights.x : 1);
            total += u * v * shadowTap(projected, x - 1.5, y - 1.5);
        }
    }
#else
    [unroll]
    for (int y = -1; y <= 1; ++y)
    {
        [unroll]
        for (int x = -1; x <= 1; ++x) total += shadowTap(projected, x, y);
    }
#endif
    return total / 9;
}
#endif
