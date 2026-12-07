#ifndef pc
float shadow_depth(float2 uv, float x, float y)
{
    float4 d;
    asm { tfetch2D d, uv, MT_shadow_depth_map_1, MinFilter = point, MagFilter = point,
          OffsetX = x, OffsetY = y };
    return d.x;
}
#endif

float visibility(float3 shadow)
{
    float value = 0;
#ifdef pc
#if WT_PASS == 9
    const int width = 2;
#else
    const int width = 4;
#endif
    [unroll] for (int y = 0; y < width; ++y)
    {
        [unroll] for (int x = 0; x < width; ++x)
        {
#if WT_PASS == 17
            if ((x == 0 || x == 3) && (y == 0 || y == 3)) continue;
#endif
            float2 uv = shadow.xy + (float2(x,y) - (width-1)*.5) / 512;
            value += MT_shadow_depth_map_1.SampleCmp(MS_shadow_depth_map_1, uv, shadow.z);
        }
    }
    return value / (WT_PASS == 9 ? 4.0 : 12.0);
#else
#if WT_PASS == 9
    [unroll] for (int y = -1; y <= 1; ++y)
        [unroll] for (int x = -1; x <= 1; ++x)
            value += step(shadow.z, shadow_depth(shadow.xy, x, y));
#else
    float2 phase;
    asm { getWeights2D phase.xy, shadow.xy, MT_shadow_depth_map_1, MagFilter = linear, MinFilter = linear };
    [unroll] for (int y = 0; y < 4; ++y)
    {
        [unroll] for (int x = 0; x < 4; ++x)
        {
            float wx = x == 0 ? 1-phase.x : x == 3 ? phase.x : 1;
            float wy = y == 0 ? 1-phase.y : y == 3 ? phase.y : 1;
            value += wx * wy * step(shadow.z, shadow_depth(shadow.xy,x-1.5,y-1.5));
        }
    }
#endif
    return value / 9;
#endif
}
