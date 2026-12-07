// A light occupies five float4s. Xenos supplies the loop's register index directly.
float3 hgLight(int index, float3 position, out float3 direction)
{
    float3 ray = HG_LIGHT(index,0).xyz - position;
    float distance2 = dot(ray, ray);
    direction = ray * rsqrt(distance2);
    float2 response = float2(1.0f / (HG_LIGHT(index,0).w + distance2), dot(direction, HG_LIGHT(index,1).xyz));
#ifdef pc
    const float minimum = 0.0001f;
#else
    const float minimum = 0;
#endif
    response = max(minimum, response * HG_LIGHT(index,3).xy + HG_LIGHT(index,3).zw);
    float cone = pow(response.y, HG_LIGHT(index,2).w) + HG_LIGHT(index,1).w;
#ifdef pc
    float attenuation = saturate(response.x) * saturate(cone);
#else
    float attenuation = response.x * cone;
#endif
    return HG_LIGHT(index,2).rgb * attenuation;
}

#if HG_PASS == 14
float3 hgLocalLights(float3 toEye, float3 normal, out float3 specular)
{
    float3 position = Camera_Position_PS - toEye;
    // The vertex-color pass uses the diffuse lobe. Its unit-power specular axis is +X.
    specular = 0;
    float3 sum = 0;
    [loop] for (int i = 0; i < simple_light_count; ++i)
    {
        float3 delta = HG_LIGHT(i,0).xyz - position;
        if (dot(delta, delta) >= HG_LIGHT(i,4).x)
            continue;
        float3 direction;
        float3 power = hgLight(i, position, direction);
        sum += power * max(0.05, dot(normal, direction));
        specular += power * saturate(direction.x);
    }
    return sum;
}
#else
#ifndef pc
float4 hgShadowPoint(float2 uv, float dx, float dy)
{
    float4 tap = 0;
    asm { tfetch2D tap, uv, shadow_depth_map_1, MinFilter=point, MagFilter=point, OffsetX=dx, OffsetY=dy };
    return tap;
}
#endif

float hgDepthTap(float3 projected, float dx, float dy)
{
#ifdef pc
    return shadow_depth_map_1.image.SampleCmp(shadow_depth_map_1.filter,
               projected.xy + float2(dx,dy) / 512, projected.z);
#else
    return step(projected.z, hgShadowPoint(projected.xy, dx, dy).r);
#endif
}

float hgShadow(float3 projected)
{
    float sum = 0;
#ifdef pc
#if HG_PASS == 9
    [unroll] for (int y = 0; y < 2; ++y)
        [unroll] for (int x = 0; x < 2; ++x)
            sum += hgDepthTap(projected, x - 0.5, y - 0.5);
    return sum * 0.25;
#else
    [unroll] for (int y = 0; y < 4; ++y)
        [unroll] for (int x = 0; x < 4; ++x)
            if ((x == 1 || x == 2) || (y == 1 || y == 2))
                sum += hgDepthTap(projected, x - 1.5, y - 1.5);
    return sum / 12;
#endif
#else
// Keep a row's taps in the running expression. The individual comparisons are
// summed before the common 1/9 normalization, including the fractional border.
#define HG_DEPTH(x,y) hgDepthTap(projected, x, y)
#if HG_PASS == 9
#define HG_ROW(y) HG_DEPTH(-1,y) + HG_DEPTH(0,y) + HG_DEPTH(1,y)
    sum = HG_ROW(-1) + HG_ROW(0) + HG_ROW(1);
#undef HG_ROW
#else
    float2 fraction;
    asm { getWeights2D fraction.xy, projected.xy, shadow_depth_map_1, MinFilter=linear, MagFilter=linear };
    float2 complement = 1 - fraction;
#define HG_WEIGHTED_ROW(y,v) complement.x * (v) * HG_DEPTH(-1.5,y) + (v) * HG_DEPTH(-0.5,y) + (v) * HG_DEPTH(0.5,y) + fraction.x * (v) * HG_DEPTH(1.5,y)
    sum = HG_WEIGHTED_ROW(-1.5, complement.y) + HG_WEIGHTED_ROW(-0.5, 1)
        + HG_WEIGHTED_ROW(0.5, 1) + HG_WEIGHTED_ROW(1.5, fraction.y);
#undef HG_WEIGHTED_ROW
#endif
#undef HG_DEPTH
    return sum / 9;
#endif
}
#endif
