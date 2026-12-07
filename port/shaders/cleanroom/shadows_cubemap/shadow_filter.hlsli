// One depth comparison per tap. The outer rows and columns carry the
// fractional coverage of a translated box kernel.
float shadow_depth(float2 uv, const float dx, const float dy)
{
#if defined(pc) && defined(SC_PORT_RETAIL)
    uint width, height;
    LocalTexture_shadow.GetDimensions(width, height);
    float2 tap = uv + (float2(dx, dy) + 3.0f / 2048.0f) / float2(width, height);
    return READ_IMAGE(shadow, tap).r;
#elif defined(pc)
    return READ_IMAGE(shadow, uv + float2(dx, dy) / 512).r;
#else
    float4 value;
    asm { tfetch2D value, uv, shadow, MinFilter=point, MagFilter=point, OffsetX=dx, OffsetY=dy };
    return value.x;
#endif
}

float visibility(float3 projected, float bias)
{
#ifdef SHADOW_POINT
    float stored = READ_IMAGE(shadow, projected.xy).r;
    return step(projected.z - stored, bias);
#else
#if !defined(pc) && !defined(SHADOW_WIDE)
    [isolate]
#endif
    float2 uv = projected.xy;
    float4 weight;
#ifdef pc
#if defined(SC_PORT_RETAIL) && !defined(SHADOW_WIDE)
    uint width, height;
    LocalTexture_shadow.GetDimensions(width, height);
    weight.xy = frac(uv * float2(width, height) + 3.0f / 2048.0f);
#elif defined(SHADOW_WIDE) || defined(SHADOW_SMALL)
    weight.xy = frac(uv * 512 + 0.5);
#else
    weight.xy = frac(uv * 512);
#endif
#elif defined(SHADOW_WIDE)
    float2 shifted = uv + 0.5;
    asm { getWeights2D weight.xy, shifted.xy, shadow, MagFilter=linear, MinFilter=linear };
#else
    asm { getWeights2D weight.xy, projected.xy, shadow, MagFilter=linear, MinFilter=linear, OffsetX=0.5, OffsetY=0.5 };
#endif
    weight.zw = 1 - weight.xy;
    // Center, edge and corner taps use distinct slope-bias distances.
    float3 limits = bias;
#ifdef SHADOW_WIDE
    limits *= float3(-2, -sqrt(5.0), -4);
#else
    limits *= float3(-1, -sqrt(20.0), -3);
#endif
    limits += projected.z;
    float sum = 0;
#define TAP(x, y, wx, wy, depth) sum += ((wx) * (wy)) * step(depth, shadow_depth(uv, x, y))
#if defined(SHADOW_SMALL) && defined(SC_PORT_RETAIL)
    TAP(-0.5, -0.5, 1, 1, limits.z);
    TAP( 0.5, -0.5, 1, 1, limits.z);
    TAP(-0.5,  0.5, 1, 1, limits.z);
    TAP( 0.5,  0.5, 1, 1, limits.z);
    return sum * 0.25;
#elif defined(SHADOW_SMALL)
    TAP(-0.5, -0.5, weight.z, weight.w, limits.z);
    TAP( 0.5, -0.5, weight.x, weight.w, limits.z);
    TAP(-0.5,  0.5, weight.z, weight.y, limits.z);
    TAP( 0.5,  0.5, weight.x, weight.y, limits.z);
    return sum;
#elif defined(SHADOW_WIDE)
#define WIDE_ROW(y, wy, rim, inner) \
    TAP(-1.5, y, weight.z, wy, rim); \
    TAP(-0.5, y, 1, wy, inner); \
    TAP( 0.5, y, 1, wy, inner); \
    TAP( 1.5, y, weight.x, wy, rim)
    WIDE_ROW(-1.5, weight.w, limits.z, limits.y);
    WIDE_ROW(-0.5, 1, limits.y, limits.x);
    WIDE_ROW( 0.5, 1, limits.y, limits.x);
    WIDE_ROW( 1.5, weight.y, limits.z, limits.y);
#undef WIDE_ROW
    return sum / 9;
#else
#define ROW(y, wy, rim, inner) \
    TAP(-1, y, weight.z, wy, rim); \
    TAP( 0, y, 1, wy, inner); \
    TAP( 1, y, weight.x, wy, rim)
    ROW(-1, weight.w, limits.z, limits.y);
    ROW( 0, 1, limits.y, limits.x);
    ROW( 1, weight.y, limits.z, limits.y);
#undef ROW
    return sum * 0.25;
#endif
#undef TAP
#endif
}
