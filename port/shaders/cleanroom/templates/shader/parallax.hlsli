#ifndef SC_PARALLAX_HLSLI
#define SC_PARALLAX_HLSLI
#if SC_PARALLAX
float2 sc_displace(float2 uv, float3 eyeTS)
{
#if category_parallax
    float4 transform = SC_P(height_map_xform);
    float2 origin = SC_UV(height_map, uv);
    float displacement = SC_SAMPLE(height_map, origin).g - 0.5f;
#if category_parallax == 3
    displacement *= SC_READ(height_scale_map, uv).g;
#endif
    displacement *= SC_P(height_scale).x;
    float2 travel = displacement * eyeTS.xy;
    float2 probe = origin + travel;
#if category_parallax == 2
    float rayHeight = displacement * eyeTS.z;
    float nextHeight = (SC_SAMPLE(height_map, probe).g - 0.5f) * SC_P(height_scale).x;
    float residual = nextHeight - rayHeight;
    if (sign(residual) != sign(displacement - rayHeight))
    {
        float denom = rayHeight - nextHeight + displacement;
        probe = origin + (abs(denom) > 1e-6f ? displacement / denom : 0.0f) * travel;
    }
    else
        probe += residual * eyeTS.xy;
#endif
    return (probe - transform.zw) / transform.xy;
#else
    return uv;
#endif
}
#endif
#endif
