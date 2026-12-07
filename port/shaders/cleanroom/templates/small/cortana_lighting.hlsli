// The hologram lights its diffuse term with a quadratic SH probe. Gloss
// receives only the constant and first-order bands of that same probe.
PARAM(float, diffuse_coefficient);
PARAM(float, specular_coefficient);
PARAM(float, area_specular_contribution);
PARAM(float, analytical_specular_contribution);
PARAM(float, environment_map_specular_contribution);
SAMPLER(2D, material_texture);
PARAM(float4, material_texture_xform);
PARAM(bool, use_material_texture);
#ifdef pc
PARAM(bool, order3_area_specular);
PARAM(bool, no_dynamic_lights);
#endif
PARAM(float3, fresnel_color);
PARAM(float, roughness);
PARAM(float, albedo_blend);
PARAM(float3, specular_tint);
PARAM(float, analytical_anti_shadow_control);
SAMPLER(2D, g_sampler_cc0236);
SAMPLER(2D, g_sampler_dd0236);
#ifdef pc
SAMPLER(2D, g_sampler_c78d78);
#endif
PARAM(float3, env_tint_color);
PARAM(float, env_roughness_scale);
SAMPLER(CUBE, dynamic_environment_map_0);
SAMPLER(CUBE, dynamic_environment_map_1);

#ifdef pc
#define LIGHT_RECORD(i, j) simple_lights[i][j]
#else
float3 Camera_Position_PS : register(c16);
float4 dynamic_environment_blend : register(c15);
float4 p_lighting_constant_0 : register(c1);
float4 p_lighting_constant_1 : register(c2);
float4 p_lighting_constant_2 : register(c3);
float4 p_lighting_constant_3 : register(c4);
float4 p_lighting_constant_4 : register(c5);
float4 p_lighting_constant_5 : register(c6);
float4 p_lighting_constant_6 : register(c7);
float4 p_lighting_constant_7 : register(c8);
float4 p_lighting_constant_8 : register(c9);
float4 p_lighting_constant_9 : register(c10);
float4 k_ps_dominant_light_direction : register(c11);
float4 k_ps_dominant_light_intensity : register(c13);
int simple_light_count : register(i0);
float4 simple_lights[80] : register(c18);
// The Xbox loop counter addresses the packed register file directly.
#define LIGHT_RECORD(i, j) simple_lights[i + j]
#endif

static const float pi = 3.1415926535;

float3 probe_linear(float3 axis)
{
    return mul(float3x3(p_lighting_constant_1.xyz, p_lighting_constant_2.xyz,
                        p_lighting_constant_3.xyz), axis);
}

float3 probe_diffuse(float3 n, bool quadratic)
{
    float3 light = 0.886227 * p_lighting_constant_0.rgb - 1.023328 * probe_linear(n);
    if (quadratic)
    {
        float3x3 crossed = float3x3(p_lighting_constant_4.xyz, p_lighting_constant_5.xyz,
                                    p_lighting_constant_6.xyz);
        float3x4 diagonal = float3x4(p_lighting_constant_7, p_lighting_constant_8,
                                     p_lighting_constant_9);
        light -= 0.858086 * mul(crossed, n * n.yzx);
        light -= 0.429043 * mul(diagonal, float4(n * n, 1.0 / 3.0));
    }
    return light / pi;
}

float3 dominant_specular(float3 eye, float3 n, float3 light, float3 flux,
                         float3 reflectance, float width, float vertex_cosine)
{
    float nv = dot(n, eye);
    float visibility = min(nv, dot(n, light));
    float3 result = 1e-5;
    if (visibility > 0)
    {
        float3 halfway = normalize(eye + light);
        float h = dot(n, halfway);
        float v = dot(eye, halfway);
        float masking = saturate(2 * h * visibility / (saturate(v) + 1e-5));

        float3 root = sqrt(min(reflectance, 0.999));
        float3 eta = (1 + root) / (1 - root);
        float3 transmitted = sqrt(eta * eta + v * v - 1);
        float3 sum = transmitted + v;
        float3 difference = transmitted - v;
        float3 ratio = (v * sum - 1) / (v * difference + 1);
        float3 fresnel = 0.5 * (difference * difference / (sum * sum + 1e-5)) * (1 + ratio * ratio);

        float h2 = h * h;
        float m = max(width, 0.05);
        float mh2 = m * m * h2;
        float beckmann = exp((h2 - 1) / mh2) / (mh2 * h2 + 1e-5);
        result = min(beckmann * masking / (pi * nv + 1e-5) * fresnel, vertex_cosine + 1) * flux;
    }
    if (analytical_anti_shadow_control > 0)
    {
        float4 green = float4(p_lighting_constant_2.xyz, p_lighting_constant_0.g);
        float4 indirect = green - float4(-0.4886025 * light, 0.2820948) * flux.g;
        float energy = dot(indirect, indirect);
        float ambient = energy > 0 ? min(energy / dot(green, green), 1) : 0;
        result *= pow(1 - ambient, 100 * analytical_anti_shadow_control);
    }
    return result;
}

void local_lights(float3 position, float3 n, float3 reflection, out float3 lambert, out float3 glossy)
{
    lambert = 0;
    glossy = 0;
#ifdef pc
    if (no_dynamic_lights) return;
    float exponent = roughness == 0 ? 0 : 0.27291 * pow(roughness, -2.1973);
#else
    float exponent = 0.27291 * pow(roughness, -2.1973);
#endif
    [loop] for (int i = 0; i < simple_light_count; ++i)
    {
        float4 source = LIGHT_RECORD(i, 0);
        float3 delta = source.xyz - position;
        float d2 = dot(delta, delta);
        if (d2 >= LIGHT_RECORD(i, 4).x) continue;

        float3 dir = delta * rsqrt(d2);
        float4 axis = LIGHT_RECORD(i, 1);
        float4 lamp = LIGHT_RECORD(i, 2);
        float4 range = LIGHT_RECORD(i, 3);
        float2 attenuation = float2(1.0 / (source.w + d2), dot(dir, axis.xyz));
        attenuation = max(0.0001, attenuation * range.xy + range.zw);
        float cone = pow(attenuation.y, lamp.w) + axis.w;
        float3 flux = lamp.rgb * (saturate(attenuation.x) * saturate(cone));
        lambert += flux * max(0.05, dot(n, dir));
        float lobe = pow(max(0, dot(dir, reflection)), exponent);
#ifdef pc
        if (exponent == 0) lobe = 1;
#endif
        glossy += flux * lobe;
    }
    glossy *= exponent;
}

float3 probe_gloss(float3 eye, float3 n, float width, float directness, float3 f0)
{
    float3 u = normalize(eye - dot(eye, n) * n);
    float2 coord = float2(dot(eye, u) + 1.0 / 64.0, max(width, 0.05));
    float4 c = TPL_SAMPLE(g_sampler_cc0236, coord);
    float4 d = TPL_SAMPLE(g_sampler_dd0236, coord);
    float3 b0 = p_lighting_constant_0.rgb;
    float3 b1 = -probe_linear(n) * directness;
    float3 b2 = probe_linear(u) * directness;
    float3 reflected = c.x * b0 + c.y * b1 + c.z * b2;
    float3 grazing = d.x * b0 + d.y * b1 + d.z * b2;
#if defined(pc) && !defined(SC_PORT_RETAIL)
    // The generic order-three lookup still samples the last two SH lobes.
    // Cortana passes zero irradiance for both of them.
    if (order3_area_specular)
    {
        float4 extra = TPL_SAMPLE(g_sampler_c78d78, coord);
        precise float higher_band = 0.0 * directness;
        reflected += extra.x * higher_band + extra.y * higher_band;
        grazing += extra.z * higher_band + extra.w * higher_band;
    }
#endif
    return reflected * f0 + (1 - f0) * (grazing * 0.01);
}

float3 probe_reflection(float3 ray, float width)
{
    ray.y = -ray.y;
#ifdef pc
    float footprint = max(length(ddx(ray)), length(ddy(ray)));
    float base = 6 * sqrt(footprint) - 0.6;
#else
    float base = 0;
#endif
    float lod = max(base, width * env_roughness_scale * 4);
    float4 a = TPL_CUBE_LOD(dynamic_environment_map_0, ray, lod);
    float4 b = TPL_CUBE_LOD(dynamic_environment_map_1, ray, lod);
    float3 color = (a.rgb * a.a * 256) * dynamic_environment_blend.rgb;
    return color + (b.rgb * b.a * 256) * (1 - dynamic_environment_blend.rgb);
}

float3 illuminate(float4 pigment, float2 uv, float3 n, float3 to_eye, float3 eye, float4 transfer)
{
    float n2 = dot(n, n);
    float3 sun = k_ps_dominant_light_direction.xyz;
    float3 flux = k_ps_dominant_light_intensity.rgb * pow(n2, 8);
    n /= sqrt(n2);
#ifdef pc
    if (p_shader_pc_specular_enabled == 0)
        return probe_diffuse(n, false) * transfer.x * pigment.rgb;
#endif
    float3 ray = (dot(eye, n) * n - eye) * 2 + eye;
    float4 material = float4(specular_coefficient, albedo_blend, environment_map_specular_contribution, roughness);
    if (use_material_texture)
        material = TPL_BIASED(material_texture, material_uv(uv, material_texture_xform));
    float3 f0 = pigment.rgb * material.g + fresnel_color * (1 - material.g);
    float3 direct = dominant_specular(eye, n, sun, flux, f0, material.a, transfer.w);
    float3 bounce, shine;
    local_lights(Camera_Position_PS - to_eye, n, ray, bounce, shine);
    float3 area = probe_gloss(eye, n, material.a, max(dot(sun, ray), 0) * 0.65 + 0.35, f0);
    float3 reflection = probe_reflection(ray, material.a) * (material.b * pigment.a * material.r);
    reflection *= env_tint_color;
    reflection *= max(area * transfer.z * specular_tint, 0.001);
    float3 spec = (shine * f0 + direct) * analytical_specular_contribution
                + max(area, 0) * area_specular_contribution;
    spec *= pigment.a * material.r * specular_tint;
    spec *= transfer.z;
    float diffuse_gain = use_material_texture ? 1 - material.r : diffuse_coefficient;
    return (bounce + probe_diffuse(n, true) * transfer.x) * diffuse_gain * pigment.rgb + spec + reflection;
}
