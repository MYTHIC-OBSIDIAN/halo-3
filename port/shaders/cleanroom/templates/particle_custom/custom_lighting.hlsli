// Each local light stores position/size, axis/ambient, color/exponent,
// two scale/bias pairs, and a squared culling radius.
float3 localLight(int i, float3 position, out float3 toLight)
{
    float3 delta = CR_LIGHT_DATA(i, 0).xyz - position;
    float distance2 = dot(delta, delta);
    toLight = delta * rsqrt(distance2);
    float2 response = float2(1 / (CR_LIGHT_DATA(i, 0).w + distance2),
                             dot(toLight, CR_LIGHT_DATA(i, 1).xyz));
    response = response * CR_LIGHT_DATA(i, 3).xy + CR_LIGHT_DATA(i, 3).zw;
#ifdef pc
    response = max(0.0001, response);
#else
    response = max(0, response);
#endif
    response.y = pow(response.y, CR_LIGHT_DATA(i, 2).a) + CR_LIGHT_DATA(i, 1).a;
#ifdef pc
    response = saturate(response);
#endif
    float intensity = response.x * response.y;
    return CR_LIGHT_DATA(i, 2).rgb * intensity;
}

void accumulateLights(float3 world, float3 n, float3 reflection, float gloss, out float3 diffuse, out float3 specular)
{
    diffuse = 0;
    specular = 0;
    [loop]
    for (int i = 0; i < lightCount; ++i)
    {
        float3 delta = CR_LIGHT_DATA(i, 0).xyz - world;
        if (dot(delta, delta) >= CR_LIGHT_DATA(i, 4).x) continue;
        float3 direction;
        float3 flux = localLight(i, world, direction);
        diffuse += flux * max(0.05, dot(n, direction));
        float cosine = max(0, dot(direction, reflection));
#ifdef pc
        float lobe = gloss == 0 ? 1 : pow(cosine, gloss);
#else
        float lobe = pow(cosine, gloss);
#endif
        specular += flux * lobe;
    }
    specular *= gloss;
}

#if CR_PHONG && (CR_STATIC || CR_DYNAMIC)
struct GlossLobe
{
    float power;
    float3 tint;
};

GlossLobe phongLobe(float3 view, float3 n, float3 base)
{
    float fresnel = pow(1 - max(dot(n, view), 0), MP_fresnel_curve_steepness.x);
    GlossLobe lobe;
    lobe.power = lerp(MP_normal_specular_power.x, MP_glancing_specular_power.x, fresnel);
    float3 tint = lerp(MP_normal_specular_tint.rgb, MP_glancing_specular_tint.rgb, fresnel);
    lobe.tint = lerp(tint, base, MP_albedo_specular_tint_blend.x);
    return lobe;
}

float3 directHighlight(GlossLobe lobe, float3 reflection, float3 direction, float3 flux)
{
    float cosine = dot(direction, reflection);
    if (cosine > 0)
        return pow(cosine, lobe.power) * ((lobe.power + 1) / 6.2832) * lobe.tint * flux;
    return 0;
}
#endif

#if CR_STATIC
struct LightProbe
{
    float3 ambient;
    float3x3 gradients;
    float3 sun;
    float3 flux;
};

#if CR_LIGHTMAP
#ifdef pc
Texture2DArray<float4> GlobalTexture_lightprobe_texture_array : register(t13);
SamplerState GlobalSampler_lightprobe_texture_array : register(s13);
Texture2DArray<float4> GlobalTexture_dominant_light_intensity_map : register(t14);
SamplerState GlobalSampler_dominant_light_intensity_map : register(s14);
#define PROBE_SLICE(name, uv, layer) GlobalTexture_##name.Sample(GlobalSampler_##name, float3(uv, layer))
#else
sampler3D lightprobe_texture_array : register(s12);
sampler3D dominant_light_intensity_map : register(s13);
float4 probeSlice(sampler3D volume, float2 uv, float zOffset)
{
    float3 coord = float3(uv, 0);
    float4 sampleValue;
    asm { tfetch3D sampleValue, coord, volume, OffsetZ = zOffset };
    return sampleValue;
}
#define PROBE_SLICE(name, uv, layer) probeSlice(name, uv, (layer) + 0.5)
#endif

float3 decodeProbePair(float4 a, float4 b, float scale)
{
    return ((a.rgb + b.rgb) * 2 - 2) * (a.a * b.a * scale);
}

LightProbe textureProbe(float2 uv)
{
    float3 coeff[4];
    [unroll]
    for (int j = 0; j < 4; ++j)
    {
        float4 lo = PROBE_SLICE(lightprobe_texture_array, uv, j * 2);
        float4 hi = PROBE_SLICE(lightprobe_texture_array, uv, j * 2 + 1);
        coeff[j] = decodeProbePair(lo, hi, (j == 3 ? sunRanges.x : probeRanges[j]));
    }
    LightProbe p;
    p.ambient = coeff[0];
    p.gradients = transpose(float3x3(coeff[3], coeff[1], -coeff[2]));
    p.flux = decodeProbePair(PROBE_SLICE(dominant_light_intensity_map, uv, 0),
                             PROBE_SLICE(dominant_light_intensity_map, uv, 1), sunRanges.y);
    float3 axis = -p.gradients[0] * 0.212656 - p.gradients[1] * 0.715158 - p.gradients[2] * 0.0721856;
#ifdef pc
    float length2 = dot(axis, axis);
    p.sun = length2 > 0 ? axis * rsqrt(length2) : 0;
#else
    p.sun = normalize(axis);
#endif
    return p;
}
#endif

float3 probeDiffuse(LightProbe p, float3 n)
{
#if CR_QUADRATIC
    return projectProbe(n, p.ambient, probe1, probe2, probe3, probe4, probe5, probe6, probe7, probe8, probe9);
#else
    float3 dc = p.ambient - 0.2820948 * p.flux;
    float3x3 residual = p.gradients;
    [unroll]
    for (int i = 0; i < 3; ++i)
        residual[i] -= (-0.4886025 * p.sun) * p.flux[i];
    float3 directional = (0.886227 * dc + (-1.023328) * mul(residual, n)) / 3.14159265;
    return directional + max(dot(p.sun, n), 0) * p.flux * 0.281;
#endif
}

#if CR_PHONG
float3 glossyProbe(LightProbe p, float3 r, float3 tint)
{
    float3 value = p.ambient.r * 0.4231425 + mul(p.gradients, r) * (-0.3805236);
#if CR_QUADRATIC
#ifndef pc
    [branch]
#endif
    if (MP_order3_area_specular.x)
    {
        float3 pairs = r * r.yzx;
        float4 squares = float4(r * r, 1.0 / 3.0);
        value += (-0.4018891) * mul(float3x3(probe4.xyz, probe5.xyz, probe6.xyz), pairs);
        value += (-0.2009446) * float3(dot(squares, probe7), dot(squares, probe8), dot(squares, probe9));
    }
#endif
    return value * tint;
}

float antiShadow(LightProbe p)
{
    float4 green = float4(p.gradients[1], p.ambient.g);
    float4 remainder = green - float4(-0.4886025 * p.sun, 0.2820948) * p.flux.g;
    float energy = dot(remainder, remainder);
    float fraction = energy / dot(green, green);
#ifdef pc
    fraction = energy > 0 ? fraction : 0;
#endif
    return pow(1 - min(fraction, 1), MP_analytical_anti_shadow_control.x * 100);
}
#endif

#if !CR_PHONG
float3 addDiffuseLights(float3 incident, float3 n, float3 reflection, float3 eye, float transfer)
{
    float3 direct, unused;
    if (!MP_no_dynamic_lights.x)
    {
        accumulateLights(cameraWorld - eye, n, reflection, 1, direct, unused);
        return direct + incident * transfer;
    }
    return incident * transfer;
}

#endif

float3 bakedLighting(LightProbe p, float3 eye, float3 n, float4 color, float mask, float4 transfer)
{
    float3 view = normalize(eye);
    float3 reflection = (dot(view, n) * n - view) * 2 + view;
#if !CR_PHONG
    return color.rgb * addDiffuseLights(probeDiffuse(p, n), n, reflection, eye, transfer.x);
#else
    float3 diffuse = probeDiffuse(p, n) * transfer.x;
    float3 highlights = 0;
    GlossLobe lobe = phongLobe(view, n, color.rgb);
    if (!MP_no_dynamic_lights.x)
    {
        float3 spots;
        accumulateLights(cameraWorld - eye, n, reflection, lobe.power, spots, highlights);
        diffuse += spots;
    }
    diffuse *= MP_diffuse_coefficient.x;
    float3 sun = directHighlight(lobe, reflection, p.sun, p.flux);
    if (MP_analytical_anti_shadow_control.x > 0) sun *= antiShadow(p);
    float3 area = glossyProbe(p, reflection, lobe.tint);
    float3 spec = (highlights + max(sun, 0)) * MP_analytical_specular_contribution.x;
    spec += max(area * MP_area_specular_contribution.x, 0);
    spec *= (mask * MP_specular_coefficient.x) * transfer.z;
    float3 result = diffuse * color.rgb + spec;
#if category_environment_mapping == 1
    float3 cubeUV = float3(reflection.x, -reflection.y, reflection.z);
#ifdef pc
    float4 env = MT_environment_map.SampleLevel(MS_environment_map, cubeUV, 0);
#else
    float4 env = texCUBElod(environment_map, float4(cubeUV, 0));
#endif
    result += env.rgb * (MP_environment_map_specular_contribution.x * mask * MP_specular_coefficient.x)
            * max(area * transfer.z, 0.001) * MP_env_tint_color.rgb * env.a;
#endif
    return result;
#endif
}
#endif
