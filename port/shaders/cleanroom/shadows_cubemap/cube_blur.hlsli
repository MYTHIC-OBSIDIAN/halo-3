#include "cube_face.hlsli"

#ifdef PIXEL_SHADER
float3 spherical_ray(float azimuth, float polar)
{
    float3 unit;
#ifdef BLUR_AZIMUTH
    float latitude_radius;
    sincos(polar, latitude_radius, unit.z);
    sincos(azimuth, unit.y, unit.x);
    unit.xy *= latitude_radius;
#else
    unit.z = cos(polar);
    unit.x = sin(polar) * cos(azimuth);
    unit.y = sin(polar) * sin(azimuth);
#endif
    return unit;
}

float2 ray_angles(float3 ray)
{
    return float2(atan2(ray.y, ray.x), acos(ray.z));
}

float4 default_ps(CrScreenIn fragment) : SV_Target
{
    float3 ray = unit_ray(fragment.uv);
    float2 angles = ray_angles(ray);
    float azimuth = angles.x;
    float polar = angles.y;
#ifdef BLUR_AZIMUTH
    float angle_step = param.x / sin(polar);
#define ARC_STEP angle_step
    float mid = azimuth;
#define ARC_SAMPLE(angle) sample_face(spherical_ray(angle, polar))
#else
#define ARC_STEP param.x
    float mid = polar;
#define ARC_SAMPLE(angle) sample_face(spherical_ray(azimuth, angle))
#endif
    // Accumulate the binomial kernel in angular order. Use the input ray
    // for the middle tap to avoid a spherical round trip at the poles.
    float4 sum = ARC_SAMPLE(mid - ARC_STEP * 5);
    sum += 10 * ARC_SAMPLE(mid - ARC_STEP * 4);
    sum += 45 * ARC_SAMPLE(mid - ARC_STEP * 3);
    sum += 120 * ARC_SAMPLE(mid - ARC_STEP * 2);
    sum += 210 * ARC_SAMPLE(mid - ARC_STEP);
    sum += 252 * sample_face(ray);
    sum += 210 * ARC_SAMPLE(mid + ARC_STEP);
    sum += 120 * ARC_SAMPLE(mid + ARC_STEP * 2);
    sum += 45 * ARC_SAMPLE(mid + ARC_STEP * 3);
    sum += 10 * ARC_SAMPLE(mid + ARC_STEP * 4);
    sum += ARC_SAMPLE(mid + ARC_STEP * 5);
    return sum * (1.0 / 1024.0);
#undef ARC_SAMPLE
#undef ARC_STEP
}
#endif
