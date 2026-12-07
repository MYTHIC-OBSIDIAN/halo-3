#ifndef CR_MESH_ATMOSPHERE
#define CR_MESH_ATMOSPHERE
#ifndef pc
float4 v_atmosphere_constant_0 : register(c233);
float4 v_atmosphere_constant_1 : register(c234);
float4 v_atmosphere_constant_2 : register(c235);
float4 v_atmosphere_constant_3 : register(c236);
float4 v_atmosphere_constant_4 : register(c237);
float4 v_atmosphere_constant_5 : register(c238);
float4 v_atmosphere_constant_extra : register(c15);
#endif

// Integrate the two exponential density profiles along the visible segment.
// The horizontal limit avoids division by a vanishing height difference.
void cr_atmosphere(float3 eye, float3 location, out float3 trans, out float3 haze)
{
    trans = 1;
    haze = 0;
    if (v_atmosphere_constant_1.w < 0) return;
    float3 ray = eye - location;
    float distanceToEye = length(ray);
    float cosine = -dot(ray / distanceToEye, v_atmosphere_constant_0.xyz);
    float travel = min(max(distanceToEye + v_atmosphere_constant_0.w, 0), v_atmosphere_constant_1.w);
    float2 height = max(float2(eye.z, location.z) - v_atmosphere_constant_3.w, 0);
    float rise = height.x - height.y;
    float2 scale = float2(v_atmosphere_constant_4.w, v_atmosphere_constant_5.w);
    float2 density = exp2((-1.44269504 * height.x) / scale);
    float2 depth;
    if (rise * rise > 0.001)
        depth = (exp2((-1.44269504 * height.y) / scale) - density) * travel * scale / rise;
    else
        depth = density * travel;
    trans = exp2(-(v_atmosphere_constant_2.rgb * depth.y + v_atmosphere_constant_3.rgb * depth.x));
#if defined(CR_CORTANA_ATMOSPHERE) && defined(SC_PORT_RETAIL)
    float g = v_atmosphere_constant_2.w;
    float d = 1.0f + g - (2.0f * g) * cosine;
    float mie = ((1.0f - g * g) / d) * rsqrt(abs(d));
    float3 phase = v_atmosphere_constant_4.rgb * (1 + cosine*cosine)
                 + v_atmosphere_constant_5.rgb * mie;
#else
    float3 phase = v_atmosphere_constant_4.rgb * (1 + cosine*cosine)
                 + v_atmosphere_constant_5.rgb * pow(v_atmosphere_constant_2.w - v_atmosphere_constant_extra.x*cosine, -1.5);
#endif
    haze = v_atmosphere_constant_1.rgb * phase * (1 - trans);
}
#endif
