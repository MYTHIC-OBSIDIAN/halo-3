// Cleanroom terrain pixel ubershader (compiled per entry point: 1, 3, 4, 5, 6/7/8, 9, 17).
// Matches templates/water_terrain/terrain.hlsl bit-for-bit using MP_uber_opts.
#ifndef entry_point
#define entry_point albedo
#endif
#include "../water_terrain/pass.hlsli"

#define WT_PRT (WT_PASS >= 6 && WT_PASS <= 8)
#define WT_DYNAMIC (WT_PASS == 9 || WT_PASS == 17)

#include "../water_terrain/frame.hlsli"

#if WT_PASS == 1
// Albedo pass: 13 material samplers (blend_map + 3 active layers x 4 maps, OR 4 layers x 3 maps).
Texture2D<float4> MT_u2d_blend : register(t0);
SamplerState MS_u2d_blend : register(s0);

Texture2D<float4> MT_u2d_base_0 : register(t1);
SamplerState MS_u2d_base_0 : register(s1);
Texture2D<float4> MT_u2d_base_1 : register(t2);
SamplerState MS_u2d_base_1 : register(s2);
Texture2D<float4> MT_u2d_base_2 : register(t3);
SamplerState MS_u2d_base_2 : register(s3);

Texture2D<float4> MT_u2d_detail_0 : register(t4);
SamplerState MS_u2d_detail_0 : register(s4);
Texture2D<float4> MT_u2d_detail_1 : register(t5);
SamplerState MS_u2d_detail_1 : register(s5);
Texture2D<float4> MT_u2d_detail_2 : register(t6);
SamplerState MS_u2d_detail_2 : register(s6);

Texture2D<float4> MT_u2d_bump_0 : register(t7);
SamplerState MS_u2d_bump_0 : register(s7);
Texture2D<float4> MT_u2d_bump_1 : register(t8);
SamplerState MS_u2d_bump_1 : register(s8);
Texture2D<float4> MT_u2d_bump_2 : register(t9);
SamplerState MS_u2d_bump_2 : register(s9);

// When count < 4: detail_bump for active slots 0, 1, 2.
// When count == 4: base_map_m_3, detail_map_m_3, bump_map_m_3.
Texture2D<float4> MT_u2d_extra_0 : register(t10);
SamplerState MS_u2d_extra_0 : register(s10);
Texture2D<float4> MT_u2d_extra_1 : register(t11);
SamplerState MS_u2d_extra_1 : register(s11);
Texture2D<float4> MT_u2d_bump_3 : register(t12);
SamplerState MS_u2d_bump_3 : register(s12);

cbuffer MaterialParameters : register(b10)
{
    uint4 MP_uber_opts;
    float4 MP_blend_map_xform;
    float4 MP_transition_threshold;
    float4 MP_transition_sharpness;
    float4 MP_dynamic_material;
    float4 MP_global_albedo_tint;
    float4 MP_base_xform_0;
    float4 MP_base_xform_1;
    float4 MP_base_xform_2;
    float4 MP_detail_xform_0;
    float4 MP_detail_xform_1;
    float4 MP_detail_xform_2;
    float4 MP_bump_xform_0;
    float4 MP_bump_xform_1;
    float4 MP_bump_xform_2;
    float4 MP_extra_xform_0;
    float4 MP_extra_xform_1;
    float4 MP_bump_xform_3;
};
#else
// Lighting passes: blend_map + env cubes (static) OR gel + shadow (dynamic).
Texture2D<float4> MT_u2d_blend : register(t0);
SamplerState MS_u2d_blend : register(s0);
#if WT_DYNAMIC
Texture2D<float4> MT_dynamic_light_gel_texture : register(t1);
SamplerState MS_dynamic_light_gel_texture : register(s1);
Texture2D<float4> MT_shadow_depth_map_1 : register(t2);
SamplerComparisonState MS_shadow_depth_map_1 : register(s2);
#else
TextureCube<float4> MT_ucube_env0 : register(t1);
SamplerState MS_ucube_env0 : register(s1);
TextureCube<float4> MT_ucube_env1 : register(t2);
SamplerState MS_ucube_env1 : register(s2);
#endif

cbuffer MaterialParameters : register(b10)
{
    uint4 MP_uber_opts;
    float4 MP_blend_map_xform;
    float4 MP_transition_threshold;
    float4 MP_transition_sharpness;
    float4 MP_dynamic_material;
#if !WT_DYNAMIC
    float4 MP_env_tint_color;
    float4 MP_env_roughness_scale;
#endif
    float4 MP_diffuse_coefficient_m_0;
    float4 MP_specular_coefficient_m_0;
    float4 MP_specular_power_m_0;
    float4 MP_fresnel_curve_steepness_m_0;
    float4 MP_specular_tint_m_0;
    float4 MP_albedo_specular_tint_blend_m_0;
    float4 MP_analytical_specular_contribution_m_0;
    float4 MP_area_specular_contribution_m_0;
    float4 MP_environment_specular_contribution_m_0;

    float4 MP_diffuse_coefficient_m_1;
    float4 MP_specular_coefficient_m_1;
    float4 MP_specular_power_m_1;
    float4 MP_fresnel_curve_steepness_m_1;
    float4 MP_specular_tint_m_1;
    float4 MP_albedo_specular_tint_blend_m_1;
    float4 MP_analytical_specular_contribution_m_1;
    float4 MP_area_specular_contribution_m_1;
    float4 MP_environment_specular_contribution_m_1;

    float4 MP_diffuse_coefficient_m_2;
    float4 MP_specular_coefficient_m_2;
    float4 MP_specular_power_m_2;
    float4 MP_fresnel_curve_steepness_m_2;
    float4 MP_specular_tint_m_2;
    float4 MP_albedo_specular_tint_blend_m_2;
    float4 MP_analytical_specular_contribution_m_2;
    float4 MP_area_specular_contribution_m_2;
    float4 MP_environment_specular_contribution_m_2;

    float4 MP_diffuse_coefficient_m_3;
    float4 MP_specular_coefficient_m_3;
    float4 MP_specular_power_m_3;
    float4 MP_fresnel_curve_steepness_m_3;
    float4 MP_specular_tint_m_3;
    float4 MP_albedo_specular_tint_blend_m_3;
    float4 MP_analytical_specular_contribution_m_3;
    float4 MP_area_specular_contribution_m_3;
    float4 MP_environment_specular_contribution_m_3;
};
#endif

// opt_words[0]:
//   [0]     morph
//   [1..2]  env (0..2)
//   [3..4]  m0 (0=diffuse, 1=glossy, 2=off)
//   [5..6]  m1
//   [7..8]  m2
//   [9..10] m3 (normalized: 0=diffuse, 1=glossy, 2=off)
//   [11..13] count (1..4)
//   [14]    glossy
// opt_words[1] (albedo pass):
//   [0..1]  L0 (channel index 0..3 of active slot 0)
//   [2..3]  L1 (channel index 0..3 of active slot 1)
//   [4..5]  L2 (channel index 0..3 of active slot 2)
//   [6..7]  L3 (channel index 0..3 of active slot 3)

float4 layer_weights_uber(float2 uv, uint w0)
{
    bool morph = (w0 & 1) != 0;
    uint m0 = (w0 >> 3) & 3;
    uint m1 = (w0 >> 5) & 3;
    uint m2 = (w0 >> 7) & 3;
    uint m3 = (w0 >> 9) & 3;
    uint count = (w0 >> 11) & 7;
    bool glossy = ((w0 >> 14) & 1) != 0;

#if WT_PASS == 1
    bool skip_blend = (count == 1 && !morph);
#else
    bool skip_blend = (count == 1 && !morph) || !glossy;
#endif
    if (skip_blend)
    {
        if (count == 4) return 0.25;
        if (count == 3) return 1.0 / 3.0;
        if (count == 2) return 0.5;
        return 1.0;
    }

    float4 channels = MT_u2d_blend.SampleBias(MS_u2d_blend, material_uv(uv, MP_blend_map_xform), ps_global_mip_bias);
    if (morph)
    {
        float f = saturate((channels.a - MP_transition_threshold.x) * MP_transition_sharpness.x);
        channels = lerp(float4(channels.rgb, 0), MP_dynamic_material, f);
    }
    float total = 0;
    if (m0 != 2) total += channels.x;
    if (m1 != 2) total += channels.y;
    if (m2 != 2) total += channels.z;
    if (m3 != 2) total += channels.w;
    // An all-zero blend map: Xenos multiplies 0 by rcp(0) and gets 0 weights; IEEE GPUs get NaN.
    if (total <= 0)
        return 0;
    return channels / total;
}

#if WT_PASS == 1
struct AlbedoFragment
{
    WT_POSITION
    float clip_plane : SV_ClipDistance;
    float4 uv : TEXCOORD0;
    float4 n : TEXCOORD1;
    float3 b : TEXCOORD2;
    float3 t : TEXCOORD3;
};

float pick_weight(float4 w, uint idx)
{
    if (idx == 0) return w.x;
    if (idx == 1) return w.y;
    if (idx == 2) return w.z;
    return w.w;
}

ColorPair albedo_ps(AlbedoFragment f)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint count = (w0 >> 11) & 7;
    uint L0 = w1 & 3;
    uint L1 = (w1 >> 2) & 3;
    uint L2 = (w1 >> 4) & 3;

    float4 w = layer_weights_uber(f.uv.xy, w0);
    float4 albedo = 0;
    float3 bump = 0;
    float2 uv = f.uv.xy;
    bool has_detail_bump = (count < 4);

    // Active slot 0 (always count >= 1)
    if (count >= 1)
    {
        float wt = pick_weight(w, L0);
        if (wt > 0)
        {
            float4 grain = MT_u2d_detail_0.SampleBias(MS_u2d_detail_0, material_uv(uv, MP_detail_xform_0), ps_global_mip_bias);
            float4 paint = MT_u2d_base_0.SampleBias(MS_u2d_base_0, material_uv(uv, MP_base_xform_0), ps_global_mip_bias);
            albedo += paint * grain * wt;
            float2 slope = MT_u2d_bump_0.SampleBias(MS_u2d_bump_0, material_uv(uv, MP_bump_xform_0), ps_global_mip_bias).xy;
            if (has_detail_bump)
                slope += MT_u2d_extra_0.SampleBias(MS_u2d_extra_0, material_uv(uv, MP_extra_xform_0), ps_global_mip_bias).xy;
            bump += float3(slope, sqrt(1 - saturate(slope.x * slope.x + slope.y * slope.y))) * wt;
        }
    }
    // Active slot 1
    if (count >= 2)
    {
        float wt = pick_weight(w, L1);
        if (wt > 0)
        {
            float4 grain = MT_u2d_detail_1.SampleBias(MS_u2d_detail_1, material_uv(uv, MP_detail_xform_1), ps_global_mip_bias);
            float4 paint = MT_u2d_base_1.SampleBias(MS_u2d_base_1, material_uv(uv, MP_base_xform_1), ps_global_mip_bias);
            albedo += paint * grain * wt;
            float2 slope = MT_u2d_bump_1.SampleBias(MS_u2d_bump_1, material_uv(uv, MP_bump_xform_1), ps_global_mip_bias).xy;
            if (has_detail_bump)
                slope += MT_u2d_extra_1.SampleBias(MS_u2d_extra_1, material_uv(uv, MP_extra_xform_1), ps_global_mip_bias).xy;
            bump += float3(slope, sqrt(1 - saturate(slope.x * slope.x + slope.y * slope.y))) * wt;
        }
    }
    // Active slot 2
    if (count >= 3)
    {
        float wt = pick_weight(w, L2);
        if (wt > 0)
        {
            float4 grain = MT_u2d_detail_2.SampleBias(MS_u2d_detail_2, material_uv(uv, MP_detail_xform_2), ps_global_mip_bias);
            float4 paint = MT_u2d_base_2.SampleBias(MS_u2d_base_2, material_uv(uv, MP_base_xform_2), ps_global_mip_bias);
            albedo += paint * grain * wt;
            float2 slope = MT_u2d_bump_2.SampleBias(MS_u2d_bump_2, material_uv(uv, MP_bump_xform_2), ps_global_mip_bias).xy;
            if (has_detail_bump)
                slope += MT_u2d_bump_3.SampleBias(MS_u2d_bump_3, material_uv(uv, MP_bump_xform_3), ps_global_mip_bias).xy;
            bump += float3(slope, sqrt(1 - saturate(slope.x * slope.x + slope.y * slope.y))) * wt;
        }
    }
    // Active slot 3 (only when count == 4, shares extra_0/extra_1/bump_3, no detail bump)
    if (count == 4)
    {
        float wt = w.w;
        if (wt > 0)
        {
            float4 grain = MT_u2d_extra_1.SampleBias(MS_u2d_extra_1, material_uv(uv, MP_extra_xform_1), ps_global_mip_bias);
            float4 paint = MT_u2d_extra_0.SampleBias(MS_u2d_extra_0, material_uv(uv, MP_extra_xform_0), ps_global_mip_bias);
            albedo += paint * grain * wt;
            float2 slope = MT_u2d_bump_3.SampleBias(MS_u2d_bump_3, material_uv(uv, MP_bump_xform_3), ps_global_mip_bias).xy;
            bump += float3(slope, sqrt(1 - saturate(slope.x * slope.x + slope.y * slope.y))) * wt;
        }
    }

    albedo.rgb *= MP_global_albedo_tint.x * 4.59479;
    float3x3 basis = float3x3(f.t, f.b, f.n.xyz);
    float bumpLen2 = dot(bump, bump);
    float3 world = mul(bumpLen2 > 1e-12 ? bump * rsqrt(bumpLen2) : float3(0, 0, 1), basis);
    ColorPair rt;
    rt.primary = albedo;
    rt.secondary = float4(world * .5 + .5, albedo.a);
    return rt;
}

#else
// ---- Lighting passes (ep 3, 4, 5, 6/7/8, 9, 17) ----
#include "../water_terrain/incident_light.hlsli"

struct Surface
{
    float diffuse;
    float gloss;
    float fresnel;
    float mass;
    float4 tint;
    float direct;
    float ambient;
    float reflection;
};

#if WT_DYNAMIC
#define WT_UBER_INDIRECT(i, w, has_env)
#else
#define WT_UBER_INDIRECT(i, w, has_env) \
    s.ambient += (w) * MP_area_specular_contribution_m_##i.x; \
    if (has_env) s.reflection += (w) * MP_environment_specular_contribution_m_##i.x;
#endif

#define WT_UBER_MIX_LAYER(i) \
void mix_uber_##i(float weight, bool has_env, inout Surface s) \
{ \
    float dye = MP_albedo_specular_tint_blend_m_##i.x; \
    float strength = weight * MP_specular_coefficient_m_##i.x; \
    s.diffuse += weight * MP_diffuse_coefficient_m_##i.x; \
    s.mass += weight; \
    s.gloss += weight * MP_specular_power_m_##i.x; \
    s.fresnel += weight * MP_fresnel_curve_steepness_m_##i.x; \
    s.tint.rgb += weight * MP_specular_tint_m_##i.rgb * (1 - dye); \
    s.tint.a += weight * dye; \
    s.direct += strength * MP_analytical_specular_contribution_m_##i.x; \
    WT_UBER_INDIRECT(i, strength, has_env) \
}

WT_UBER_MIX_LAYER(0)
WT_UBER_MIX_LAYER(1)
WT_UBER_MIX_LAYER(2)
WT_UBER_MIX_LAYER(3)

Surface read_surface_uber(float2 uv, uint w0)
{
    uint env = (w0 >> 1) & 3;
    uint m0 = (w0 >> 3) & 3;
    uint m1 = (w0 >> 5) & 3;
    uint m2 = (w0 >> 7) & 3;
    uint m3 = (w0 >> 9) & 3;
    bool glossy = ((w0 >> 14) & 1) != 0;
    bool has_env = (env != 0);

    Surface s = (Surface)0;
    s.mass = .001;
    s.gloss = .001;
    s.fresnel = .005;
    float4 w = layer_weights_uber(uv, w0);

    if (m0 == 1) mix_uber_0(w.x, has_env, s);
    else if (m0 == 0) s.diffuse += w.x;

    if (m1 == 1) mix_uber_1(w.y, has_env, s);
    else if (m1 == 0) s.diffuse += w.y;

    if (m2 == 1) mix_uber_2(w.z, has_env, s);
    else if (m2 == 0) s.diffuse += w.z;

    if (m3 == 1) mix_uber_3(w.w, has_env, s);
    else if (m3 == 0) s.diffuse += w.w;

    if (glossy)
    {
        float norm = 1.0 / max(s.mass, .001);
        s.gloss *= norm;
        s.fresnel *= norm;
    }
    return s;
}

#if WT_PRT
#include "../shader/hlsl_vertex_types.hlsli"
#else
struct LitFragment
{
    WT_POSITION
#if WT_DYNAMIC
    float4 clip0 : SV_ClipDistance0;
    float2 clip1 : SV_ClipDistance1;
#else
    float clip_plane : SV_ClipDistance;
#endif
#if WT_PASS == 4
    float4 texcoord : TEXCOORD0;
#else
    float2 texcoord : TEXCOORD0;
#endif
    float3 n : TEXCOORD1;
    float3 b : TEXCOORD2;
    float3 t : TEXCOORD3;
#if WT_PASS == 3
    float4 atlas : TEXCOORD4_centroid;
    float3 to_eye : TEXCOORD5;
#else
    float3 to_eye : TEXCOORD4;
#endif
#if WT_DYNAMIC
    float4 projector : TEXCOORD5;
#endif
#if WT_PASS == 4
    float4 red : TEXCOORD5;
    float4 green : TEXCOORD6;
    float4 blue : TEXCOORD7;
    float3 sun : TEXCOORD8;
    float4 extinction : COLOR0;
#else
    float3 extinction : COLOR0;
    float3 fog : COLOR1;
#endif
};
#endif

float3 specular_light(Incident l, float3 normal_ws, float3 mirror_ws, float nv, float gloss)
{
    if (dot(l.direction, normal_ws) > 0 && nv > 0)
    {
        float cosine = dot(l.direction, mirror_ws);
        if (cosine <= 0) return 0;
        return l.energy * (pow(cosine, gloss) * ((gloss + 1) / 6.2832));
    }
    return 0;
}

float3 gloss_color(Surface s, float3 base, float nv)
{
    float3 facing = lerp(s.tint.rgb, base, s.tint.a);
    float edge = 1 - saturate(nv);
    float fresnel = edge > 0 ? pow(edge, s.fresnel) : (s.fresnel <= 0 ? 1 : 0);
    return lerp(facing, 1, fresnel);
}

#if WT_DYNAMIC
#include "../water_terrain/terrain_shadow.hlsli"
#if WT_PASS == 9
#define WT_LIGHT_ENTRY dynamic_light_ps
#else
#define WT_LIGHT_ENTRY dynamic_light_cine_ps
#endif

ColorPair WT_LIGHT_ENTRY(LitFragment f)
{
    uint w0 = MP_uber_opts.x;
    bool glossy = ((w0 >> 14) & 1) != 0;

    Surface s = read_surface_uber(f.texcoord, w0);
    float3 normal_ws = WT_GBUFFER(normal_texture, f.screen.xy).xyz * 2 - 1;
    float3 eye = normalize(f.to_eye);
    float3 point_ws = Camera_Position_PS - f.to_eye;
    float4 source = WT_LIGHT(0, 0);
    float3 delta = source.xyz - point_ws;
    Incident l = sample_light(0, source, delta, dot(delta, delta));
    float3 projected = f.projector.xyz / f.projector.w;
    l.energy *= MT_dynamic_light_gel_texture.SampleBias(MS_dynamic_light_gel_texture, material_uv(projected.xy, p_lighting_constant_4), ps_global_mip_bias).rgb;
    float3 lit = 0;
    if (dot(l.energy, l.energy) > 1e-7)
    {
        float4 paint = WT_GBUFFER(albedo_texture, f.screen.xy);
        lit = l.energy * dot(l.direction, normal_ws) * paint.rgb * s.diffuse;
        if (glossy)
        {
            float nv = dot(normal_ws, eye);
            float3 mirror_ws = normalize((nv * normal_ws - eye) * 2 + eye);
            float3 highlight = specular_light(l, normal_ws, mirror_ws, nv, s.gloss);
            lit += paint.a * gloss_color(s, paint.rgb, nv) * highlight * s.direct;
        }
        lit *= visibility(projected);
    }
    return store_radiance(float4(lit * f.extinction * g_exposure.x, 1));
}

#else
struct Probe
{
    float3 constant_term;
    float3x3 first_order;
    Incident sun;
};

#if WT_PRT
Probe read_probe(CrLightingVaryings f)
#else
Probe read_probe(LitFragment f)
#endif
{
    Probe p;
#if WT_PASS == 5 || WT_PRT
    p.constant_term = p_lighting_constant_0.rgb;
    p.first_order = float3x3(p_lighting_constant_1.rgb, p_lighting_constant_2.rgb, p_lighting_constant_3.rgb);
    p.sun.direction = k_ps_dominant_light_direction.xyz;
    p.sun.energy = k_ps_dominant_light_intensity.rgb;
#else
#if WT_PASS == 3
    float3 scales = p_lightmap_compress_constant_0.xyz;
    p.constant_term = WT_PROBE_PAIR(lightprobe_texture_array, f.atlas.xy, 0, scales.x);
    float3 y = WT_PROBE_PAIR(lightprobe_texture_array, f.atlas.xy, 2, scales.y);
    float3 z = WT_PROBE_PAIR(lightprobe_texture_array, f.atlas.xy, 4, scales.z);
    float3 x = WT_PROBE_PAIR(lightprobe_texture_array, f.atlas.xy, 6, p_lightmap_compress_constant_1.x);
    p.first_order = transpose(float3x3(x, y, -z));
    p.sun.energy = WT_PROBE_PAIR(dominant_light_intensity_map, f.atlas.xy, 0, p_lightmap_compress_constant_1.y);
    float3 direction = -p.first_order[0] * .212656 - p.first_order[1] * .715158 - p.first_order[2] * .0721856;
    float norm2 = dot(direction, direction);
    p.sun.direction = norm2 > 0 ? direction * rsqrt(norm2) : 0;
#else
    p.constant_term = float3(f.red.x, f.green.x, f.blue.x);
    p.first_order = float3x3(f.red.wyz * float3(1, 1, -1), f.green.wyz * float3(1, 1, -1),
                             f.blue.wyz * float3(1, 1, -1));
    p.sun.energy = f.sun;
    float3 direction = (f.red.wyz * .212656 + f.green.wyz * .715158 + f.blue.wyz * .0721856) * float3(-1, -1, 1);
    float norm2 = dot(direction, direction);
    p.sun.direction = norm2 > 0 ? direction * rsqrt(norm2) : 0;
#endif
#endif
    return p;
}

float3 irradiance(Probe p, float3 n, bool diffuse)
{
#if WT_PASS == 3 || WT_PASS == 4
    if (diffuse)
    {
        float3 basis = -.4886025 * p.sun.direction;
        p.first_order[0] -= basis * p.sun.energy.r;
        p.first_order[1] -= basis * p.sun.energy.g;
        p.first_order[2] -= basis * p.sun.energy.b;
        p.constant_term -= .2820948 * p.sun.energy;
    }
#endif
    float3 value = .886227 * p.constant_term + (-1.023328) * mul(p.first_order, n);
#if WT_PASS == 5 || WT_PRT
    float3 mixed = n * n.yzx;
    float4 square = float4(n * n, 1.0 / 3.0);
    float3x3 cross_terms = float3x3(p_lighting_constant_4.rgb, p_lighting_constant_5.rgb, p_lighting_constant_6.rgb);
    float3x4 diagonal = float3x4(p_lighting_constant_7, p_lighting_constant_8, p_lighting_constant_9);
    value += (-.858086) * mul(cross_terms, mixed);
    value -= .429043 * mul(diagonal, square);
#endif
    value /= 3.1415926535;
#if WT_PASS == 3 || WT_PASS == 4
    if (diffuse)
        value += max(dot(p.sun.direction, n), 0) * p.sun.energy * .281;
#endif
    return value;
}

float3 reflected_environment_uber(float3 ray, float3 indirect, float gloss, uint env)
{
    ray.y = -ray.y;
    float3 direction = normalize(ray);
    float footprint = max(length(ddx(direction)), length(ddy(direction)));
    float floorLod = 6 * sqrt(footprint) - 0.6f;
    if (env == 1)
    {
        float4 sky = MT_ucube_env0.SampleLevel(MS_ucube_env0, ray, max(0, floorLod));
        return sky.rgb * indirect * MP_env_tint_color.rgb * sky.a;
    }
    float rough = max(.01, 1.01 - gloss / 200);
    float mip = max(floorLod, rough * MP_env_roughness_scale.x * 4);
    float4 a = MT_ucube_env0.SampleLevel(MS_ucube_env0, ray, mip);
    float4 b = MT_ucube_env1.SampleLevel(MS_ucube_env1, ray, mip);
    float3 t = dynamic_environment_blend.rgb;
    return ((a.rgb * a.a * 256) * t + (b.rgb * b.a * 256) * (1 - t)) * MP_env_tint_color.rgb * indirect;
}

#if WT_PRT
ColorPair static_prt_ps(CrLightingVaryings f)
#else
ColorPair WT_JOIN(entry_point, _ps)(LitFragment f)
#endif
{
    uint w0 = MP_uber_opts.x;
    uint env = (w0 >> 1) & 3;
    bool glossy = ((w0 >> 14) & 1) != 0;

    Probe probe = read_probe(f);
#if WT_PRT
    Surface s = read_surface_uber(f.uv.xy, w0);
    float2 screen = f.position.xy;
    float3 to_eye = f.toEye;
    float3 extinction = f.trans;
    float3 scatter = f.haze;
    float4 transfer = f.transfer;
#else
    Surface s = read_surface_uber(f.texcoord.xy, w0);
    float2 screen = f.screen.xy;
    float3 to_eye = f.to_eye;
    float3 extinction = f.extinction.rgb;
#if WT_PASS == 4
    float3 scatter = float3(f.texcoord.zw, f.extinction.w);
#else
    float3 scatter = f.fog;
#endif
    float4 transfer = 1;
#endif
    float3 n = WT_GBUFFER(normal_texture, screen).xyz * 2 - 1;
    float3 eye = normalize(to_eye);
    float3 mirror_ws = -normalize(reflect(eye, n));
    float3 diffuse, specular;
    local_lighting(Camera_Position_PS - to_eye, n, mirror_ws, s.gloss, diffuse, specular);
    float4 paint = WT_GBUFFER(albedo_texture, screen);
    float3 lit = paint.rgb * (irradiance(probe, n, true) * transfer.x + diffuse) * s.diffuse;
    if (glossy)
    {
        float nv = dot(n, eye);
        float3 sky = max(0, irradiance(probe, mirror_ws, false)) * transfer.z;
        float3 env_light = 0;
        if (env != 0)
            env_light = reflected_environment_uber(mirror_ws, sky, s.gloss, env) * s.reflection;
        float3 sun = specular_light(probe.sun, n, mirror_ws, nv, s.gloss) * transfer.w;
        lit += paint.a * gloss_color(s, paint.rgb, nv) * (env_light + sky * s.ambient + (specular + sun) * s.direct);
    }
    return store_radiance(float4((lit * extinction + scatter) * g_exposure.x, 1));
}
#endif
#endif
