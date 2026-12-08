// Cleanroom shader pixel ubershader (compiled per entry point and material-family bucket).
// Matches templates/shader/shader.fx bit-for-bit using MP_uber_opts while keeping every
// bucket strictly <= 16 pixel samplers (mobile Vulkan maxPerStageDescriptorSamplers).
//
// UBER_BUCKET:
//   0  gbuffer  (ep 1 albedo, ep 2 static_default)
//   1  debug    (ep 13 lightmap_debug_mode)
//   2  vc_def   (ep 14 static_per_vertex_color, deferred)
//   3  vc_fwd   (ep 14 static_per_vertex_color, forward)
//   4  def_ct   (ep 3..8 static lighting, deferred, Cook-Torrance)
//   5  def_std  (ep 3..8 static lighting, deferred, standard models)
//   6  def_org  (ep 3..8 static lighting, deferred, organism)
//   7  fwd_ct   (ep 3..8 static lighting, forward, Cook-Torrance)
//   8  fwd_std  (ep 3..8 static lighting, forward, standard models)
//   9  dyn_def  (ep 9,17 dynamic_light, deferred, standard + CT)
//   10 dyn_org  (ep 9,17 dynamic_light, deferred, organism)
//   11 dyn_fwd  (ep 9,17 dynamic_light, forward, standard + CT)

#include "../shader/passes.hlsli"

#define SC_PASS_albedo 1
#define SC_PASS_static_default 2
#define SC_PASS_static_per_pixel 3
#define SC_PASS_static_per_vertex 4
#define SC_PASS_static_sh 5
#define SC_PASS_static_prt_ambient 6
#define SC_PASS_static_prt_linear 7
#define SC_PASS_static_prt_quadratic 8
#define SC_PASS_dynamic_light 9
#define SC_PASS_lightmap_debug_mode 13
#define SC_PASS_static_per_vertex_color 14
#define SC_PASS_dynamic_light_cinematic 17
#define SC_JOIN_I(a, b) a##b
#define SC_JOIN(a, b) SC_JOIN_I(a, b)
#define SC_PASS SC_JOIN(SC_PASS_, entry_point)

#define SC_GBUFFER (SC_PASS == 1 || SC_PASS == 2)
#define SC_STATIC (SC_PASS >= 3 && SC_PASS <= 8)
#define SC_DYNAMIC (SC_PASS == 9 || SC_PASS == 17)
#define SC_VERTEX_COLOR (SC_PASS == 14)

#define UBER_HAS_FORWARD (UBER_BUCKET == 3 || UBER_BUCKET == 7 || UBER_BUCKET == 8 || UBER_BUCKET == 11)
#define UBER_HAS_ALBEDO (UBER_BUCKET == 0 || UBER_HAS_FORWARD)
#define UBER_HAS_BUMP (UBER_BUCKET == 0 || UBER_BUCKET == 1 || UBER_BUCKET == 7 || UBER_BUCKET == 8 || UBER_BUCKET == 11)
#define UBER_HAS_PARALLAX (UBER_BUCKET == 0 || UBER_BUCKET >= 4)
#define UBER_HAS_ALPHA (UBER_BUCKET != 1 && UBER_ALPHA_TEST)
#define UBER_HAS_EMISSIVE (UBER_BUCKET >= 2 && UBER_BUCKET <= 8)
#define UBER_HAS_ENV (UBER_BUCKET >= 4 && UBER_BUCKET <= 8)
#define UBER_HAS_CT (UBER_BUCKET == 4 || UBER_BUCKET == 7 || UBER_BUCKET == 9 || UBER_BUCKET == 11)
#define UBER_HAS_STD (UBER_BUCKET == 5 || UBER_BUCKET == 8 || UBER_BUCKET == 9 || UBER_BUCKET == 11)
#define UBER_HAS_ORG (UBER_BUCKET == 6 || UBER_BUCKET == 10)
#define UBER_HAS_SMASK (UBER_BUCKET == 4 || UBER_BUCKET == 5 || UBER_BUCKET == 7 || UBER_BUCKET == 8 || UBER_BUCKET == 9 || UBER_BUCKET == 11)

#include "../shader/surface_globals.hlsli"

#define UBER_TEX2D(name, slot) Texture2D<float4> MT_##name : register(t##slot); SamplerState MS_##name : register(s##slot);
#define UBER_CUBE(name, slot) TextureCube<float4> MT_##name : register(t##slot); SamplerState MS_##name : register(s##slot);
#define UBER_SHADOW(name, slot) Texture2D<float4> MT_##name : register(t##slot); SamplerComparisonState MS_##name : register(s##slot);

// Per-bucket texture declarations (strictly <= 14 material samplers; <= 16 total with ep=3 lightmaps at t13/t14).
#if UBER_BUCKET == 0
UBER_TEX2D(u2d_0, 0)
UBER_TEX2D(u2d_1, 1)
UBER_TEX2D(u2d_2, 2)
UBER_TEX2D(u2d_3, 3)
UBER_TEX2D(u2d_bump_0, 4)
UBER_TEX2D(u2d_bump_1, 5)
UBER_TEX2D(u2d_4, 6)
UBER_TEX2D(u2d_5, 7)
#if UBER_ALPHA_TEST
UBER_TEX2D(u2d_6, 8)
#define TEX_ALPHA u2d_6
#endif
#define TEX_ALB0 u2d_0
#define TEX_ALB1 u2d_1
#define TEX_ALB2 u2d_2
#define TEX_ALB3 u2d_3
#define TEX_BUMP0 u2d_bump_0
#define TEX_BUMP1 u2d_bump_1
#define TEX_PAR0 u2d_4
#define TEX_PAR1 u2d_5
#elif UBER_BUCKET == 1
UBER_TEX2D(u2d_bump_0, 0)
UBER_TEX2D(u2d_bump_1, 1)
#define TEX_BUMP0 u2d_bump_0
#define TEX_BUMP1 u2d_bump_1
#elif UBER_BUCKET == 2
UBER_TEX2D(u2d_6, 0)
UBER_TEX2D(u2d_si0, 1)
UBER_TEX2D(u2d_si1, 2)
UBER_TEX2D(u2d_si2, 3)
#define TEX_ALPHA u2d_6
#define TEX_SI0 u2d_si0
#define TEX_SI1 u2d_si1
#define TEX_SI2 u2d_si2
#elif UBER_BUCKET == 3
UBER_TEX2D(u2d_0, 0)
UBER_TEX2D(u2d_1, 1)
UBER_TEX2D(u2d_2, 2)
UBER_TEX2D(u2d_3, 3)
UBER_TEX2D(u2d_6, 4)
UBER_TEX2D(u2d_si0, 5)
UBER_TEX2D(u2d_si1, 6)
UBER_TEX2D(u2d_si2, 7)
#define TEX_ALB0 u2d_0
#define TEX_ALB1 u2d_1
#define TEX_ALB2 u2d_2
#define TEX_ALB3 u2d_3
#define TEX_ALPHA u2d_6
#define TEX_SI0 u2d_si0
#define TEX_SI1 u2d_si1
#define TEX_SI2 u2d_si2
#elif UBER_BUCKET == 4
UBER_TEX2D(g_sampler_cc0236, 0)
UBER_TEX2D(g_sampler_dd0236, 1)
UBER_TEX2D(g_sampler_c78d78, 2)
UBER_TEX2D(u2d_mat, 3)
UBER_TEX2D(u2d_smask, 4)
UBER_TEX2D(u2d_4, 5)
UBER_TEX2D(u2d_5, 6)
UBER_TEX2D(u2d_6, 7)
UBER_TEX2D(u2d_si0, 8)
UBER_TEX2D(u2d_si1, 9)
UBER_TEX2D(u2d_si2, 10)
UBER_CUBE(ucube_env0, 11)
UBER_CUBE(ucube_env1, 12)
#define TEX_MAT u2d_mat
#define TEX_SMASK u2d_smask
#define TEX_PAR0 u2d_4
#define TEX_PAR1 u2d_5
#define TEX_FENV u2d_5
#define TEX_ALPHA u2d_6
#define TEX_SI0 u2d_si0
#define TEX_SI1 u2d_si1
#define TEX_SI2 u2d_si2
#elif UBER_BUCKET == 5
UBER_TEX2D(u2d_smask, 0)
UBER_TEX2D(u2d_4, 1)
UBER_TEX2D(u2d_5, 2)
UBER_TEX2D(u2d_6, 3)
UBER_TEX2D(u2d_si0, 4)
UBER_TEX2D(u2d_si1, 5)
UBER_TEX2D(u2d_si2, 6)
UBER_TEX2D(u2d_fenv, 7)
UBER_CUBE(ucube_env0, 8)
UBER_CUBE(ucube_env1, 9)
#define TEX_SMASK u2d_smask
#define TEX_PAR0 u2d_4
#define TEX_PAR1 u2d_5
#define TEX_ALPHA u2d_6
#define TEX_SI0 u2d_si0
#define TEX_SI1 u2d_si1
#define TEX_SI2 u2d_si2
#define TEX_FENV u2d_fenv
#elif UBER_BUCKET == 6
UBER_TEX2D(specular_map, 0)
UBER_TEX2D(occlusion_parameter_map, 1)
UBER_TEX2D(subsurface_map, 2)
UBER_TEX2D(transparence_map, 3)
UBER_TEX2D(u2d_4, 4)
UBER_TEX2D(u2d_5, 5)
UBER_TEX2D(u2d_6, 6)
UBER_TEX2D(u2d_si0, 7)
UBER_TEX2D(u2d_si1, 8)
UBER_TEX2D(u2d_si2, 9)
UBER_CUBE(ucube_env0, 10)
UBER_CUBE(ucube_env1, 11)
#define TEX_PAR0 u2d_4
#define TEX_PAR1 u2d_5
#define TEX_FENV u2d_5
#define TEX_ALPHA u2d_6
#define TEX_SI0 u2d_si0
#define TEX_SI1 u2d_si1
#define TEX_SI2 u2d_si2
#elif UBER_BUCKET == 7
// Graph-colored fwd_ct (13 material samplers -> 15 total on ep=3):
UBER_TEX2D(g_sampler_cc0236, 0)
UBER_TEX2D(g_sampler_dd0236, 1)
UBER_TEX2D(g_sampler_c78d78, 2)
UBER_TEX2D(u2d_0, 3)
UBER_TEX2D(u2d_1, 4)
UBER_TEX2D(u2d_bump_0, 5)
UBER_TEX2D(u2d_mat, 6)
UBER_TEX2D(u2d_bump_1, 7)
UBER_TEX2D(u2d_4, 8)
UBER_TEX2D(u2d_smask, 9)
UBER_TEX2D(u2d_2, 10)
UBER_CUBE(ucube_env0, 11)
UBER_CUBE(ucube_env1, 12)
#define TEX_ALB0 u2d_0
#define TEX_ALB1 u2d_1
#define TEX_ALB2 u2d_2
#define TEX_BUMP0 u2d_bump_0
#define TEX_BUMP1 u2d_bump_1
#define TEX_MAT u2d_mat
#define TEX_SMASK u2d_smask
#define TEX_PAR0 u2d_4
#define TEX_ALPHA u2d_bump_1
#define TEX_FENV u2d_bump_1
#define TEX_SI0 u2d_4
#define TEX_SI1 u2d_2
#define TEX_SI2 u2d_bump_1
#elif UBER_BUCKET == 8
// Graph-colored fwd_std (13 material samplers -> 15 total on ep=3):
UBER_TEX2D(u2d_0, 0)
UBER_TEX2D(u2d_1, 1)
UBER_TEX2D(u2d_bump_0, 2)
UBER_TEX2D(u2d_bump_1, 3)
UBER_TEX2D(u2d_4, 4)
UBER_TEX2D(u2d_si0, 5)
UBER_TEX2D(u2d_2, 6)
UBER_TEX2D(u2d_smask, 7)
UBER_TEX2D(u2d_si1, 8)
UBER_TEX2D(u2d_3, 9)
UBER_TEX2D(u2d_fenv, 10)
UBER_CUBE(ucube_env0, 11)
UBER_CUBE(ucube_env1, 12)
#define TEX_ALB0 u2d_0
#define TEX_ALB1 u2d_1
#define TEX_ALB2 u2d_2
#define TEX_ALB3 u2d_3
#define TEX_BUMP0 u2d_bump_0
#define TEX_BUMP1 u2d_bump_1
#define TEX_PAR0 u2d_4
#define TEX_PAR1 u2d_smask
#define TEX_SMASK u2d_smask
#define TEX_ALPHA u2d_2
#define TEX_SI0 u2d_si0
#define TEX_SI1 u2d_si1
#define TEX_SI2 u2d_3
#define TEX_FENV u2d_fenv
#elif UBER_BUCKET == 9
UBER_SHADOW(shadow_depth_map_1, 0)
UBER_TEX2D(dynamic_light_gel_texture, 1)
UBER_TEX2D(u2d_mat, 2)
UBER_TEX2D(u2d_smask, 3)
UBER_TEX2D(u2d_4, 4)
UBER_TEX2D(u2d_5, 5)
UBER_TEX2D(u2d_6, 6)
#define TEX_MAT u2d_mat
#define TEX_SMASK u2d_smask
#define TEX_PAR0 u2d_4
#define TEX_PAR1 u2d_5
#define TEX_ALPHA u2d_6
#elif UBER_BUCKET == 10
UBER_SHADOW(shadow_depth_map_1, 0)
UBER_TEX2D(dynamic_light_gel_texture, 1)
UBER_TEX2D(specular_map, 2)
UBER_TEX2D(occlusion_parameter_map, 3)
UBER_TEX2D(subsurface_map, 4)
UBER_TEX2D(u2d_4, 5)
UBER_TEX2D(u2d_5, 6)
UBER_TEX2D(u2d_6, 7)
#define TEX_PAR0 u2d_4
#define TEX_PAR1 u2d_5
#define TEX_ALPHA u2d_6
#elif UBER_BUCKET == 11
UBER_SHADOW(shadow_depth_map_1, 0)
UBER_TEX2D(dynamic_light_gel_texture, 1)
UBER_TEX2D(u2d_0, 2)
UBER_TEX2D(u2d_1, 3)
UBER_TEX2D(u2d_2, 4)
UBER_TEX2D(u2d_3, 5)
UBER_TEX2D(u2d_bump_0, 6)
UBER_TEX2D(u2d_bump_1, 7)
UBER_TEX2D(u2d_4, 8)
UBER_TEX2D(u2d_5, 9)
UBER_TEX2D(u2d_6, 10)
UBER_TEX2D(u2d_smask, 11)
UBER_TEX2D(u2d_mat, 12)
#define TEX_ALB0 u2d_0
#define TEX_ALB1 u2d_1
#define TEX_ALB2 u2d_2
#define TEX_ALB3 u2d_3
#define TEX_BUMP0 u2d_bump_0
#define TEX_BUMP1 u2d_bump_1
#define TEX_PAR0 u2d_4
#define TEX_PAR1 u2d_5
#define TEX_ALPHA u2d_6
#define TEX_SMASK u2d_smask
#define TEX_MAT u2d_mat
#endif

#define U_T_I(n) MT_##n
#define U_S_I(n) MS_##n
#define U_T(n) U_T_I(n)
#define U_S(n) U_S_I(n)
#define U_SAMPLE(n, uv) U_T(n).Sample(U_S(n), uv)
#define U_BIASED(n, uv) U_T(n).SampleBias(U_S(n), uv, ps_global_mip_bias)
#define U_LOD(n, uv, lod) U_T(n).SampleLevel(U_S(n), uv, lod)

cbuffer MaterialParameters : register(b10)
{
    uint4 MP_uber_opts;
#if UBER_HAS_ALBEDO
    float4 MP_albedo_color;
    float4 MP_albedo_color2;
    float4 MP_albedo_color3;
    float4 MP_neutral_gray;
    float4 MP_base_map_xform;
    float4 MP_detail_map_xform;
    float4 MP_detail_map2_xform;
    float4 MP_detail_map3_xform;
    float4 MP_change_color_map_xform;
    float4 MP_detail_map_overlay_xform;
    float4 MP_color_mask_map_xform;
    float4 MP_primary_change_color;
    float4 MP_secondary_change_color;
    float4 MP_tertiary_change_color;
    float4 MP_quaternary_change_color;
#elif UBER_HAS_EMISSIVE
    float4 MP_primary_change_color;
#endif
#if UBER_HAS_PARALLAX
    float4 MP_height_scale;
    float4 MP_height_map_xform;
    float4 MP_height_scale_map_xform;
#endif
#if UBER_HAS_BUMP
    float4 MP_bump_map_xform;
    float4 MP_bump_detail_map_xform;
#endif
#if UBER_HAS_ALPHA
    float4 MP_alpha_test_map_xform;
#endif
#if UBER_HAS_EMISSIVE
    float4 MP_self_illum_intensity;
    float4 MP_self_illum_map_xform;
    float4 MP_self_illum_color;
    float4 MP_alpha_mask_map_xform;
    float4 MP_noise_map_a_xform;
    float4 MP_noise_map_b_xform;
    float4 MP_color_medium;
    float4 MP_color_sharp;
    float4 MP_color_wide;
    float4 MP_thinness_medium;
    float4 MP_thinness_sharp;
    float4 MP_thinness_wide;
    float4 MP_channel_a;
    float4 MP_channel_b;
    float4 MP_channel_c;
    float4 MP_self_illum_detail_map_xform;
    float4 MP_meter_map_xform;
    float4 MP_meter_color_off;
    float4 MP_meter_color_on;
    float4 MP_meter_value;
    float4 MP_primary_change_color_blend;
#endif
#if UBER_HAS_ENV
    float4 MP_env_tint_color;
    float4 MP_env_roughness_scale;
    float4 MP_flat_envmap_matrix_x;
    float4 MP_flat_envmap_matrix_y;
    float4 MP_flat_envmap_matrix_z;
    float4 MP_hemisphere_percentage;
    float4 MP_env_bloom_override;
    float4 MP_env_bloom_override_intensity;
#endif
#if UBER_BUCKET == 0 || UBER_BUCKET == 1 || UBER_BUCKET == 2 || UBER_BUCKET == 3 || UBER_HAS_ENV
    float4 MP_env_bloom_override_output;
#endif
#if UBER_HAS_SMASK
    float4 MP_specular_mask_texture_xform;
#endif
#if UBER_HAS_CT || UBER_HAS_STD || UBER_HAS_ORG
    float4 MP_diffuse_coefficient;
    float4 MP_specular_tint;
#if SC_STATIC
    bool4 MP_no_dynamic_lights;
#endif
#endif
#if UBER_HAS_CT || UBER_HAS_STD
    float4 MP_specular_coefficient;
    float4 MP_analytical_specular_contribution;
#if SC_STATIC
    float4 MP_area_specular_contribution;
    float4 MP_environment_map_specular_contribution;
    bool4 MP_order3_area_specular;
    float4 MP_analytical_anti_shadow_control;
#endif
    float4 MP_roughness;
#endif
#if UBER_HAS_CT
    float4 MP_material_texture_xform;
    bool4 MP_use_material_texture;
    float4 MP_fresnel_color;
    float4 MP_albedo_blend;
#endif
#if UBER_HAS_STD
    float4 MP_normal_specular_power;
    float4 MP_normal_specular_tint;
    float4 MP_glancing_specular_power;
    float4 MP_glancing_specular_tint;
    float4 MP_fresnel_curve_steepness;
    float4 MP_albedo_specular_tint_blend;
#if SC_STATIC
    float4 MP_fresnel_coefficient;
    float4 MP_fresnel_curve_bias;
#endif
#endif
#if UBER_HAS_ORG
    float4 MP_diffuse_tint;
    float4 MP_analytical_specular_coefficient;
    float4 MP_specular_power;
    float4 MP_subsurface_coefficient;
    float4 MP_subsurface_tint;
    float4 MP_subsurface_propagation_bias;
    float4 MP_subsurface_normal_detail;
    float4 MP_final_tint;
#if SC_STATIC
    float4 MP_area_specular_coefficient;
    float4 MP_environment_map_coefficient;
    float4 MP_environment_map_tint;
    float4 MP_rim_coefficient;
    float4 MP_rim_tint;
    float4 MP_rim_power;
    float4 MP_rim_start;
    float4 MP_rim_maps_transition_ratio;
    float4 MP_ambient_coefficient;
    float4 MP_ambient_tint;
    float4 MP_transparence_coefficient;
    float4 MP_transparence_tint;
    float4 MP_transparence_normal_bias;
    float4 MP_transparence_normal_detail;
#endif
#endif
};

// opt_words[0]:
//   [0..3]   albedo (0..9)
//   [4..5]   bump_mapping (0..2)
//   [6]      do_alpha_test (alpha_test != 0 && SC_ALPHA)
//   [7..8]   specular_mask (0..2)
//   [9..11]  material_model (0..7)
//   [12..13] environment_mapping (0..3)
//   [14]     rotating (misc == 3)
//   [15]     use_atoc ((mm == 3 || mm == 4) && blend == 0)
// opt_words[1]:
//   [0..3]   self_illumination (0..8)
//   [4..6]   blend_mode (0..5)
//   [7..8]   parallax (0..3)
//   [9]      is_multiply (blend == 2 || blend == 4)

static const float sc_detail_gain = 4.59479;

float2 sc_uv_uber(float2 uv, float4 tr, bool rotating)
{
    if (rotating)
    {
        float s, c;
        sincos(tr.x, s, c);
        float2 v = uv - tr.zw;
        return mul(float2x2(c, -s, s, c), v) * tr.y + tr.zw;
    }
    return uv * tr.xy + tr.zw;
}

float sc_blend_alpha_uber(float coverage, float materialAlpha, uint blendMode, bool isMultiply)
{
    if (blendMode == 0) return coverage;
    if (blendMode == 1) return 0;
    if (isMultiply) return 1;
    return materialAlpha;
}

float3 sc_gamma2_uber(float3 linearColor)
{
    return linearColor <= 0 ? 0 : sqrt(linearColor);
}

CrAccumOut sc_targets_uber(float4 color, bool clampColor, bool useMaterialBlend, float3 bloom, bool overrideBloom,
                           uint blendMode, bool isMultiply)
{
    CrAccumOut pair;
    if (blendMode == 5 && useMaterialBlend)
        color.rgb *= color.a;
    if (clampColor)
        color.rgb = max(color.rgb, 0);
    if (isMultiply && useMaterialBlend)
    {
        pair.ldr = color * g_exposure.w;
        pair.hdr = float4(overrideBloom ? bloom : color.rgb, color.a) * g_exposure.z;
    }
    else
    {
        pair.ldr.rgb = color.rgb;
        pair.ldr.a = color.a * g_exposure.w;
        pair.hdr.rgb = overrideBloom ? bloom : color.rgb / g_exposure.y;
        pair.hdr.a = color.a * g_exposure.z;
    }
    if (LDR_gamma2) pair.ldr.rgb = sc_gamma2_uber(pair.ldr.rgb);
    if (HDR_gamma2) pair.hdr.rgb = sc_gamma2_uber(pair.hdr.rgb);
    return pair;
}

#if UBER_HAS_ALBEDO
float4 sc_layer_mix(float4 first, float4 second, float weight)
{
    return (1 - weight) * first + weight * second;
}

float sc_black_point(float pivot, float detailAlpha)
{
    float midpoint = (pivot + 1) * 0.5f;
    float ramp = saturate((detailAlpha - pivot) / (midpoint - pivot));
    return midpoint * ramp + saturate(detailAlpha - midpoint);
}

float4 sc_albedo_uber(float2 uv, uint albedo, bool rotating)
{
    if (albedo == 2)
        return MP_albedo_color;

    float4 pigment = U_BIASED(TEX_ALB0, sc_uv_uber(uv, MP_base_map_xform, rotating));
    float4 grain = U_BIASED(TEX_ALB1, sc_uv_uber(uv, MP_detail_map_xform, rotating));

    if (albedo == 0)
        return float4(pigment.rgb * (grain.rgb * sc_detail_gain), pigment.a * grain.a) * MP_albedo_color;

    if (albedo == 8)
    {
        float3 coverage = U_BIASED(TEX_ALB2, sc_uv_uber(uv, MP_color_mask_map_xform, rotating)).rgb;
        float4 neutral = float4(MP_neutral_gray.rgb, 1);
        float4 tint = ((1 - coverage.x) + coverage.x * MP_albedo_color / neutral)
                    * ((1 - coverage.y) + coverage.y * MP_albedo_color2 / neutral)
                    * ((1 - coverage.z) + coverage.z * MP_albedo_color3 / neutral);
        return float4(pigment.rgb * (grain.rgb * sc_detail_gain), pigment.a * grain.a) * tint;
    }
    if (albedo == 3 || albedo == 4)
    {
        float4 weights = U_BIASED(TEX_ALB2, sc_uv_uber(uv, MP_change_color_map_xform, rotating));
        float3 tint = (1 - weights.x) + weights.x * MP_primary_change_color.rgb;
        tint *= (1 - weights.y) + weights.y * MP_secondary_change_color.rgb;
        if (albedo == 4)
        {
            tint *= (1 - weights.z) + weights.z * MP_tertiary_change_color.rgb;
            tint *= (1 - weights.w) + weights.w * MP_quaternary_change_color.rgb;
        }
        return float4(sc_detail_gain * pigment.rgb * grain.rgb * tint, pigment.a * grain.a);
    }

    float4 second = U_BIASED(TEX_ALB2, sc_uv_uber(uv, MP_detail_map2_xform, rotating));
    if (albedo == 7 || albedo == 9)
    {
        float3 rgb = pigment.rgb * (sc_detail_gain * sc_detail_gain) * grain.rgb * second.rgb;
        float opacity = (albedo == 9) ? sc_black_point(pigment.a, grain.a * second.a) : (pigment.a * grain.a * second.a);
        return float4(rgb, opacity);
    }
#ifdef TEX_ALB3
    if (albedo == 5)
    {
        float4 third = U_BIASED(TEX_ALB3, sc_uv_uber(uv, MP_detail_map3_xform, rotating));
        float twice = 2 * pigment.a;
        grain = sc_layer_mix(grain, second, saturate(twice));
        grain = sc_layer_mix(grain, third, saturate(twice - 1));
    }
    else
#endif
    {
        grain = sc_layer_mix(grain, second, pigment.a);
    }
#ifdef TEX_ALB3
    if (albedo == 6)
    {
        float4 overlay = U_BIASED(TEX_ALB3, sc_uv_uber(uv, MP_detail_map_overlay_xform, rotating));
        return float4(pigment.rgb * (sc_detail_gain * sc_detail_gain) * grain.rgb, grain.a) * overlay;
    }
#endif
    return float4(sc_detail_gain * pigment.rgb * grain.rgb, grain.a);
}
#endif

#if UBER_HAS_BUMP
float3 sc_unpack_normal(float2 slopes)
{
    float2 squares = slopes * slopes;
    float height = sqrt(1 - min(squares.x + squares.y, 1));
    return normalize(float3(slopes, height));
}

float3 sc_world_normal_uber(float2 uv, float3x3 frame, uint bumpMode, bool rotating)
{
    if (bumpMode == 0)
        return frame[2];
    float3 local = sc_unpack_normal(U_BIASED(TEX_BUMP0, sc_uv_uber(uv, MP_bump_map_xform, rotating)).xy);
    if (bumpMode == 2)
    {
        float3 detail = sc_unpack_normal(U_BIASED(TEX_BUMP1, sc_uv_uber(uv, MP_bump_detail_map_xform, rotating)).xy);
        local.xy += detail.xy;
        local = normalize(local);
    }
    return normalize(mul(local, frame));
}
#endif

#if UBER_HAS_PARALLAX
float2 sc_displace_uber(float2 uv, float3 eyeTS, uint parallax, bool rotating)
{
    if (parallax == 0)
        return uv;
    float4 transform = MP_height_map_xform;
    float2 origin = sc_uv_uber(uv, transform, rotating);
    float displacement = U_SAMPLE(TEX_PAR0, origin).g - 0.5f;
#ifdef TEX_PAR1
    if (parallax == 3)
        displacement *= U_SAMPLE(TEX_PAR1, sc_uv_uber(uv, MP_height_scale_map_xform, rotating)).g;
#endif
    displacement *= MP_height_scale.x;
    float2 travel = displacement * eyeTS.xy;
    float2 probe = origin + travel;
    if (parallax == 2)
    {
        float rayHeight = displacement * eyeTS.z;
        float nextHeight = (U_SAMPLE(TEX_PAR0, probe).g - 0.5f) * MP_height_scale.x;
        float residual = nextHeight - rayHeight;
        if (sign(residual) != sign(displacement - rayHeight))
        {
            float denom = rayHeight - nextHeight + displacement;
            probe = origin + (abs(denom) > 1e-6 ? (displacement / denom) : 0.0f) * travel;
        }
        else
            probe += residual * eyeTS.xy;
    }
    return (probe - transform.zw) / transform.xy;
}
#endif

float sc_coverage_uber(float2 uv, bool doAlphaTest, bool rotating)
{
#if UBER_HAS_ALPHA
    if (doAlphaTest)
    {
        float alpha = U_SAMPLE(TEX_ALPHA, sc_uv_uber(uv, MP_alpha_test_map_xform, rotating)).a;
        clip(alpha - 128.0f / 255.0f);
        return alpha;
    }
#endif
    return 1;
}

#if UBER_HAS_EMISSIVE
float3 sc_emission_uber(float2 uv, inout float3 diffuse, uint si, bool rotating)
{
    if (si == 0)
        return 0;
    if (si == 3)
    {
        float edge = max(1 - abs(U_SAMPLE(TEX_SI1, sc_uv_uber(uv, MP_noise_map_a_xform, rotating)).r
                               - U_SAMPLE(TEX_SI2, sc_uv_uber(uv, MP_noise_map_b_xform, rotating)).r), 1e-6f);
        float narrow = pow(edge, MP_thinness_sharp.x);
        float middle = pow(edge, MP_thinness_medium.x);
        float broad = pow(edge, MP_thinness_wide.x);
        float4 m = MP_color_medium, s = MP_color_sharp, w = MP_color_wide;
        float3 glow = m.rgb * m.a * (middle - narrow) + s.rgb * s.a * narrow + w.rgb * w.a * (broad - middle);
        return glow * U_SAMPLE(TEX_SI0, sc_uv_uber(uv, MP_alpha_mask_map_xform, rotating)).a * MP_self_illum_intensity.x;
    }
    if (si == 4)
    {
        float3 glow = diffuse * MP_self_illum_color.rgb * MP_self_illum_intensity.x;
        diffuse = 0;
        return glow;
    }
    if (si == 6)
    {
        float4 dial = U_SAMPLE(TEX_SI0, sc_uv_uber(uv, MP_meter_map_xform, rotating));
        float3 display = MP_meter_value.x >= dial.a ? MP_meter_color_on.rgb : MP_meter_color_off.rgb;
        return dial.r >= 0.5f ? display : 0;
    }
    float4 emission = U_SAMPLE(TEX_SI0, sc_uv_uber(uv, MP_self_illum_map_xform, rotating));
    if (si == 2)
    {
        float4 a = MP_channel_a, b = MP_channel_b, c = MP_channel_c;
        emission.rgb = emission.r * a.a * a.rgb + emission.g * b.a * b.rgb + emission.b * c.a * c.rgb;
        return emission.rgb * MP_self_illum_intensity.x;
    }
    if (si == 7)
    {
        float lift = max(emission.g * 10 - 9, 0);
        float3 base = lift + (1 - lift) * diffuse;
        float mix = MP_primary_change_color_blend.x;
        float3 tint = mix * MP_primary_change_color.rgb + (1 - mix) * MP_self_illum_color.rgb;
        return base * tint * MP_self_illum_intensity.x * emission.rgb;
    }
    if (si == 5)
        emission *= U_SAMPLE(TEX_SI1, sc_uv_uber(uv, MP_self_illum_detail_map_xform, rotating)) * sc_detail_gain;
    emission *= MP_self_illum_color;
    if (si == 8)
        return emission.rgb * (emission.a * MP_self_illum_intensity.x);
    return emission.rgb * MP_self_illum_intensity.x;
}
#endif

#if UBER_HAS_ENV
float3 sc_environment_uber(float3 reflection, float4 specular, float3 incident, inout float3 bloom, uint env)
{
    if (env == 0)
        return 0;
    if (env == 1 || env == 2)
    {
        reflection.y = -reflection.y;
        float3 direction = normalize(reflection);
        float footprint = max(length(ddx(direction)), length(ddy(direction)));
        float floorLod = 6 * sqrt(footprint) - 0.6f;
        if (env == 1)
        {
            float4 texel = MT_ucube_env0.SampleLevel(MS_ucube_env0, reflection, max(0, floorLod));
            return texel.rgb * specular.rgb * incident * MP_env_tint_color.rgb * texel.a;
        }
        float mip = max(floorLod, specular.w * MP_env_roughness_scale.x * 4);
        float4 nearProbe = MT_ucube_env0.SampleLevel(MS_ucube_env0, reflection, mip);
        float4 farProbe = MT_ucube_env1.SampleLevel(MS_ucube_env1, reflection, mip);
        float3 weight = dynamic_environment_blend.rgb;
        float3 radiance = nearProbe.rgb * nearProbe.a * 256 * weight + farProbe.rgb * farProbe.a * 256 * (1 - weight);
        return radiance * specular.rgb * MP_env_tint_color.rgb * incident;
    }
    float2 axes = float2(dot(reflection, MP_flat_envmap_matrix_x.xyz), dot(reflection, MP_flat_envmap_matrix_y.xyz));
    float depth = dot(reflection, MP_flat_envmap_matrix_z.xyz);
    float radius = sqrt(max((depth + 1) / max(MP_hemisphere_percentage.x, 1e-6f), 0.0f));
    float2 uv = (1 + axes * radius / sqrt(max(dot(axes, axes), 1e-12f))) * 0.5f;
    float3 radiance = U_SAMPLE(TEX_FENV, uv).rgb;
    float luminance = dot(radiance, float3(0.299f, 0.587f, 0.114f));
    float4 threshold = MP_env_bloom_override;
    bloom = max(luminance - threshold.a, 0) * threshold.rgb * MP_env_bloom_override_intensity.x * g_exposure.x;
    return radiance * specular.rgb * MP_env_tint_color.rgb;
}
#endif

// =========================================================================
// Entry points
// =========================================================================

#if SC_GBUFFER
struct ScAlbedoInput
{
    float4 position : SV_Position;
    float clipDistance : SV_ClipDistance;
    float2 uv : TEXCOORD0;
    float4 normal : TEXCOORD1;
    float3 bitangent : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 eye : TEXCOORD4;
};

CrAccumOut albedo_ps(ScAlbedoInput pixel)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint albedo = w0 & 0xf;
    uint bumpMode = (w0 >> 4) & 0x3;
    bool doAlphaTest = ((w0 >> 6) & 1) != 0;
    bool rotating = ((w0 >> 14) & 1) != 0;
    bool useAtoc = ((w0 >> 15) & 1) != 0;
    uint parallax = (w1 >> 7) & 0x3;

    float3x3 frame = float3x3(pixel.tangent, pixel.bitangent, pixel.normal.xyz);
    float2 uv = sc_displace_uber(pixel.uv, mul(frame, normalize(pixel.eye)), parallax, rotating);
    float coverage = sc_coverage_uber(uv, doAlphaTest, rotating);
    float3 n = sc_world_normal_uber(uv, frame, bumpMode, rotating);
    float4 pigment = sc_albedo_uber(uv, albedo, rotating);

    CrAccumOut buffers;
    buffers.ldr = pigment;
    if (useAtoc)
        buffers.ldr.a = coverage;
    buffers.hdr = float4(n * 0.5f + 0.5f, buffers.ldr.a);
    return buffers;
}

CrAccumOut static_default_ps(ScAlbedoInput pixel)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint env = (w0 >> 12) & 0x3;
    uint blendMode = (w1 >> 4) & 0x7;
    bool isMultiply = ((w1 >> 9) & 1) != 0;
    float4 ldr = albedo_ps(pixel).ldr;
    return sc_targets_uber(ldr, true, true, MP_env_bloom_override_output.rgb, env == 3, blendMode, isMultiply);
}

#elif SC_PASS == 13
struct ScDebugInput
{
    float4 position : SV_Position;
    float clipDistance : SV_ClipDistance;
    float2 lightUv : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float2 uv : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 bitangent : TEXCOORD4;
    float3 eye : TEXCOORD5;
};

float sc_checker_axis(float cell)
{
    float halfCell = cell * 0.5f;
    return halfCell - floor(halfCell);
}

CrAccumOut lightmap_debug_mode_ps(ScDebugInput pixel)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint bumpMode = (w0 >> 4) & 0x3;
    uint env = (w0 >> 12) & 0x3;
    bool rotating = ((w0 >> 14) & 1) != 0;
    uint blendMode = (w1 >> 4) & 0x7;
    bool isMultiply = ((w1 >> 9) & 1) != 0;

    float3x3 frame = float3x3(pixel.tangent, pixel.bitangent, pixel.normal);
    float3 mapped = sc_world_normal_uber(pixel.uv, frame, bumpMode, rotating);

    float mode = p_render_debug_mode.x;
    float4 color;
    if (mode < 1.0f) color = float4(pixel.lightUv, 0, 0);
    else if (mode < 2.0f)
    {
        float2 texel = floor(pixel.lightUv * 1024.0f);
        float4 tile = float4(1, 0.7f, 0.3f, 0);
        color = (sc_checker_axis(texel.x) == 0) == (sc_checker_axis(texel.y) == 0) ? tile : 0;
    }
    else if (mode < 3.0f) color = float4(pixel.normal, 0);
    else if (mode < 4.0f) color = float4(mapped, 0);
    else if (mode < 5.0f) color = float4(pixel.tangent, 0);
    else if (mode < 6.0f) color = float4(pixel.bitangent, 0);
    else if (mode < 9.0f) color = 0;
    else if (mode < 10.0f) color = float4(pixel.uv, 0, 0);
    else color = 0;

    return sc_targets_uber(color, true, false, MP_env_bloom_override_output.rgb, env == 3, blendMode, isMultiply);
}

#elif SC_VERTEX_COLOR
SC_BUFFER(14) cbuffer SimpleLightsPS
{
    float simple_light_count;
    float3 simple_light_count_pad;
    float4 simple_lights[16][5];
};
Texture2D<float4> albedo_texture : register(t16);

struct ScVertexColorInput
{
    float4 position : SV_Position;
    float clipDistance : SV_ClipDistance;
    float3 uv : TEXCOORD0;
    float3 vertexLight : TEXCOORD1;
    float3 eye : TEXCOORD2;
    float3 normal : TEXCOORD3;
    float3 bitangent : TEXCOORD4;
    float3 tangent : TEXCOORD5;
    float3 transmission : COLOR0;
    float3 fog : COLOR1;
};

float3 sc_point_light(int i, float3 position, out float3 ray)
{
    ray = simple_lights[i][0].xyz - position;
    float distanceSq = dot(ray, ray);
    ray *= rsqrt(distanceSq);
    float2 atten = float2(1 / (simple_lights[i][0].w + distanceSq), dot(ray, simple_lights[i][1].xyz));
    float4 ramp = simple_lights[i][3];
    atten = max(0.0001f, atten * ramp.xy + ramp.zw);
    float cone = pow(atten.y, simple_lights[i][2].w) + simple_lights[i][1].w;
    return simple_lights[i][2].rgb * (saturate(atten.x) * saturate(cone));
}

float3 sc_local_lighting(float3 position, float3 normal)
{
    float3 sum = 0;
    [loop]
    for (int i = 0; i < simple_light_count; ++i)
    {
        float3 ray = simple_lights[i][0].xyz - position;
        float distanceSq = dot(ray, ray);
        if (distanceSq >= simple_lights[i][4].x)
            continue;
        float3 direction;
        float3 radiance = sc_point_light(i, position, direction);
        sum += radiance * max(0.05f, dot(normal, direction));
    }
    return sum;
}

CrAccumOut static_per_vertex_color_ps(ScVertexColorInput pixel)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint albedo = w0 & 0xf;
    bool doAlphaTest = ((w0 >> 6) & 1) != 0;
    uint env = (w0 >> 12) & 0x3;
    bool rotating = ((w0 >> 14) & 1) != 0;
    uint si = w1 & 0xf;
    uint blendMode = (w1 >> 4) & 0x7;
    bool isMultiply = ((w1 >> 9) & 1) != 0;

    float3 normal = normalize(pixel.normal);
    float coverage = sc_coverage_uber(pixel.uv.xy, doAlphaTest, rotating);
    float4 paint;
#if UBER_HAS_FORWARD
    if (actually_calc_albedo)
        paint = sc_albedo_uber(pixel.uv.xy, albedo, rotating);
    else
#endif
        paint = albedo_texture.Load(int3(pixel.position.xy, 0));

    float3 glow = sc_emission_uber(pixel.uv.xy, paint.rgb, si, rotating) * g_alt_exposure.x;
    float3 color;
    if (isMultiply)
    {
        color = pixel.vertexLight * paint.rgb + glow;
        if (blendMode == 4) color *= 2;
    }
    else
    {
        float3 irradiance = pixel.vertexLight + sc_local_lighting(Camera_Position_PS - pixel.eye, normal);
        color = (irradiance * paint.rgb + glow) * pixel.transmission;
        if (blendMode != 1) color += pixel.fog;
        color *= g_exposure.x;
    }
    return sc_targets_uber(float4(color, sc_blend_alpha_uber(coverage, paint.a, blendMode, isMultiply)),
                           true, true, MP_env_bloom_override_output.rgb, env == 3, blendMode, isMultiply);
}

#else
// ---- Static & Dynamic Lighting Passes (ep 3, 4, 5, 6/7/8, 9, 17) ----
#define CR_SLOT_LightingPS
#define CR_SLOT_LightmapCompressPS
#include "../shader/hlsl_vertex_types.hlsli"
#include "../shader/lighting.hlsli"
#include "../shader/lightmaps.hlsli"

Texture2D<float4> albedo_texture : register(t16);
Texture2D<float4> normal_texture : register(t17);

struct CrShading
{
    float3 n, originalNormal, eye, reflected, world;
    float3 pigment;
    float2 uv;
    float mask;
    float4 transfer;
};

float3 cr_phong(float lobeCos, float power, float3 irradiance)
{
    if (lobeCos <= 0) return 0;
    return pow(lobeCos, power) * ((power + 1) / 6.2832) * irradiance;
}

float cr_shininess(float width)
{
    if (width == 0) return 0;
    return 0.27291 * pow(width, -2.1973);
}

#if UBER_HAS_CT
float4 cr_cook_parameters_uber(float2 uv, bool rotating)
{
    float4 params = float4(MP_specular_coefficient.x, MP_albedo_blend.x,
#if SC_STATIC
        MP_environment_map_specular_contribution.x,
#else
        0,
#endif
        MP_roughness.x);
    if (MP_use_material_texture.x)
        params = U_BIASED(TEX_MAT, sc_uv_uber(uv, MP_material_texture_xform, rotating));
    return params;
}

float3 cr_beckmann(CrShading s, CrSun sun, float3 f0, float width)
{
    float nv = dot(s.n, s.eye);
    float visible = min(nv, dot(s.n, sun.dir));
    if (visible <= 0) return 0.00001;
    float3 h = normalize(s.eye + sun.dir);
    float nh = dot(s.n, h), vh = dot(s.eye, h);
    float geometry = saturate(2 * nh * visible / (saturate(vh) + 0.00001));
    float3 root = sqrt(min(f0, 0.999));
    float3 eta = (1 + root) / (1 - root);
    float3 g = sqrt(eta * eta + vh * vh - 1);
    float3 plus = g + vh, minus = g - vh;
    float3 ratio = (vh * plus - 1) / (vh * minus + 1);
    float3 fresnel = 0.5 * (minus * minus / (plus * plus + 0.00001)) * (1 + ratio * ratio);
    float m = max(width, 0.05), nh2 = nh * nh;
    float d = exp((nh2 - 1) / (m * m * nh2)) / (m * m * nh2 * nh2 + 0.00001);
    return sun.energy * min(d * geometry / (3.14159265 * nv + 0.00001) * fresnel, 1 + s.transfer.w);
}

#if SC_STATIC
float3 cr_integrated_specular_uber(CrShading s, CrProbe p, CrSun sun, float3 f0, float width)
{
    float3 z = s.n, x = normalize(s.eye - z * dot(s.eye, z)), y = cross(z, x);
    float2 uv = float2(dot(s.eye, x) + 0.015625, max(width, 0.05));
    float atten = max(dot(sun.dir, s.reflected), 0) * 0.65 + 0.35;
    float4 spec = MT_g_sampler_cc0236.Sample(MS_g_sampler_cc0236, uv);
    float4 schlick = MT_g_sampler_dd0236.Sample(MS_g_sampler_dd0236, uv);
    float3 zTerm = -mul(p.gradient, z), xTerm = mul(p.gradient, x);
    float3 base = spec.x * p.dc + (spec.y * zTerm + spec.z * xTerm) * atten;
    float3 edge = schlick.x * p.dc + (schlick.y * zTerm + schlick.z * xTerm) * atten;
    [branch] if (MP_order3_area_specular.x)
    {
        float3 q6 = -1.7320508 * (mul(p.mixed, z * z.yzx) + 0.5 * mul(p.diagonal, float4(z * z, 1.0 / 3)));
        float3 q7 = mul(p.mixed, x * z.yzx + x.yzx * z) + mul(p.diagonal, float4(x * z, 0));
        float3 q8 = -mul(p.mixed, x * x.yzx - y * y.yzx) - mul(p.diagonal, float4(0.5 * (x * x - y * y), 0));
        float4 high = MT_g_sampler_c78d78.Sample(MS_g_sampler_c78d78, uv);
        base += (spec.w * q6 + high.x * q7 + high.y * q8) * atten;
        edge += (schlick.w * q6 + high.z * q7 + high.w * q8) * atten;
    }
    return base * f0 + (1 - f0) * edge * 0.01;
}
#endif
#endif

#if UBER_HAS_STD
void cr_phong_parameters_uber(CrShading s, out float power, out float3 tint)
{
    float base = max(1 - max(dot(s.n, s.eye), 0), 0.0f);
    float edge = base > 0 ? pow(base, MP_fresnel_curve_steepness.x) : (MP_fresnel_curve_steepness.x <= 0 ? 1 : 0);
    power = lerp(MP_normal_specular_power.x, MP_glancing_specular_power.x, edge);
    tint = lerp(lerp(MP_normal_specular_tint.rgb, MP_glancing_specular_tint.rgb, edge),
                s.pigment, MP_albedo_specular_tint_blend.x);
}

#if SC_STATIC
float3 cr_rough_sun(float cosine, float width, float3 energy)
{
    if (cosine <= 0) return 0;
    float c = cosine;
    float w2 = width * width, c2 = c * c;
    float falloff = (1 - c2) / max(c2, 1e-12f);
    falloff = w2 != 0 ? falloff / w2 : 0;
    return 3.1415926 * w2 * c * c2 * exp(-falloff) * energy;
}

float3 cr_rough_area(CrProbe p, float3 dir, float w, bool quadratic)
{
    float first = -0.60 * (0.5128945834 - 0.1407369526 * w - 0.00266006662 * w * w);
    float3 value = p.dc * 0.282095 + mul(p.gradient, dir) * first;
    [branch] if (quadratic)
    {
        float second = -0.5 * (0.7212524717 - 0.5541015389 * w + 0.07960539966 * w * w);
        value += second * (mul(p.mixed, dir * dir.yzx) + mul(p.diagonal, float4(dir * dir, 1.0 / 3)));
    }
    return max(value, 0);
}
#endif
#endif

#if UBER_HAS_ORG
float3 cr_subsurface_normal_uber(CrShading s, float3 dir, float alpha)
{
    return normalize(lerp(s.originalNormal, s.n, MP_subsurface_normal_detail.x)
                    + dir * (MP_subsurface_propagation_bias.x * alpha));
}

#if SC_STATIC
void cr_organism_uber(CrShading s, CrProbe p, CrSun sun, inout float3 diffuse, out float3 shine,
                      out float4 env, out float3 incident)
{
    float4 skin = MT_specular_map.SampleBias(MS_specular_map, s.uv, ps_global_mip_bias);
    float power = skin.a * MP_specular_power.x;
    CrLobes local = (CrLobes)0;
    if (!MP_no_dynamic_lights.x)
        local = cr_point_lights(s.world, s.n, s.reflected, power * dot(skin.rgb, skin.rgb), false);
    diffuse = (local.diffuse + diffuse) * MP_diffuse_coefficient.x * MP_diffuse_tint.rgb;
    float3 key = cr_phong(dot(s.reflected, sun.dir), power, sun.energy);
    float3 area = max(-0.3805236 * mul(p.gradient, s.reflected), 0);
    shine = ((key + local.glossy * 0.33) * MP_analytical_specular_coefficient.x
           + area * MP_area_specular_coefficient.x) * MP_specular_tint.rgb * skin.rgb;
    env = float4(MP_environment_map_tint.rgb * MP_environment_map_coefficient.x * skin.rgb, 1);
    incident = s.transfer.z;
    float ao = MT_occlusion_parameter_map.SampleBias(MS_occlusion_parameter_map, s.uv, ps_global_mip_bias).x;
    if (MP_rim_coefficient.x > 0.01)
    {
        float start = MP_rim_start.x;
        float edge = saturate((saturate(1 - dot(s.eye, s.n)) - start) / max(1 - start, 0.001));
        float3 rim = sun.energy * (edge > 0 ? pow(edge, MP_rim_power.x) : (MP_rim_power.x <= 0 ? 1 : 0)) * MP_rim_tint.rgb * MP_rim_coefficient.x;
        shine += rim * MP_rim_maps_transition_ratio.x * skin.rgb;
        diffuse += rim * (1 - MP_rim_maps_transition_ratio.x);
    }
    if (MP_ambient_coefficient.x > 0.01)
        diffuse += ao * p.dc * MP_ambient_tint.rgb * MP_ambient_coefficient.x;
    if (MP_subsurface_coefficient.x > 0.01)
    {
        float4 scatter = MT_subsurface_map.SampleBias(MS_subsurface_map, s.uv, ps_global_mip_bias);
        float3 dir = cr_subsurface_normal_uber(s, sun.dir, scatter.a);
        float3 indirect = max(-0.3805236 * mul(p.gradient, dir), 0);
        if (!MP_no_dynamic_lights.x)
            indirect += cr_point_lights(s.world, s.originalNormal, float3(0, 0, 1), power, false).diffuse;
        shine += indirect * MP_subsurface_tint.rgb * MP_subsurface_coefficient.x * scatter.rgb * ao;
    }
    if (MP_transparence_coefficient.x > 0.01)
    {
        float4 trans = MT_transparence_map.SampleBias(MS_transparence_map, s.uv, ps_global_mip_bias);
        float3 light = max(0.3805236 * mul(p.gradient, s.eye), 0);
        light += cr_point_lights(s.world, -s.eye, 0, 1, true).diffuse;
        float bias = MP_transparence_normal_bias.x;
        float alignment = dot(s.eye, normalize(lerp(s.originalNormal, s.n, MP_transparence_normal_detail.x)));
        if (bias < 0) alignment = 1 - alignment;
        shine += light * saturate(1 - alignment * abs(bias * trans.a)) * MP_transparence_tint.rgb
               * MP_transparence_coefficient.x * trans.rgb;
    }
    shine *= MP_final_tint.rgb;
    diffuse *= MP_final_tint.rgb;
}
#else
float3 cr_organism_direct_uber(CrShading s, CrSun sun)
{
    float4 skin = MT_specular_map.SampleBias(MS_specular_map, s.uv, ps_global_mip_bias);
    float power = skin.a * MP_specular_power.x * dot(skin.rgb, skin.rgb);
    float cosine = dot(sun.dir, s.reflected);
    float3 gleam = cosine > 0 ? pow(cosine, power) * sun.energy * (power * 0.33) : 0;
    float3 light = gleam * MP_analytical_specular_coefficient.x * MP_specular_tint.rgb * skin.rgb;
    if (MP_subsurface_coefficient.x > 0.01)
    {
        float4 scatter = MT_subsurface_map.SampleBias(MS_subsurface_map, s.uv, ps_global_mip_bias);
        float3 dir = cr_subsurface_normal_uber(s, sun.dir, scatter.a);
        light += saturate(dot(sun.dir, dir)) * sun.energy * MP_subsurface_tint.rgb
               * MP_subsurface_coefficient.x * scatter.rgb
               * MT_occlusion_parameter_map.SampleBias(MS_occlusion_parameter_map, s.uv, ps_global_mip_bias).x;
    }
    light += saturate(dot(sun.dir, s.n)) * sun.energy * MP_diffuse_coefficient.x * MP_diffuse_tint.rgb * s.pigment;
    return light * MP_final_tint.rgb;
}
#endif
#endif

float4 cr_surface_uber(CrLightingVaryings pixel, uint w0, uint w1, out CrShading s, out float coverage)
{
    uint albedo = w0 & 0xf;
    uint bumpMode = (w0 >> 4) & 0x3;
    bool doAlphaTest = ((w0 >> 6) & 1) != 0;
    uint specMask = (w0 >> 7) & 0x3;
    bool rotating = ((w0 >> 14) & 1) != 0;
    uint parallax = (w1 >> 7) & 0x3;

    s = (CrShading)0;
    s.eye = normalize(pixel.toEye);
    s.world = Camera_Position_PS - pixel.toEye;
    s.originalNormal = pixel.n.xyz;
    float3x3 frame = float3x3(pixel.t, pixel.b, pixel.n.xyz);
    s.uv = sc_displace_uber(pixel.uv.xy, mul(frame, s.eye), parallax, rotating);
    coverage = sc_coverage_uber(s.uv, doAlphaTest, rotating);
    float4 pigment;
#if UBER_HAS_FORWARD
    if (actually_calc_albedo)
    {
        s.n = sc_world_normal_uber(s.uv, frame, bumpMode, rotating);
        pigment = sc_albedo_uber(s.uv, albedo, rotating);
    }
    else
#endif
    {
        int3 cell = int3(pixel.position.xy, 0);
        s.n = normal_texture.Load(cell).xyz * 2 - 1;
        pigment = albedo_texture.Load(cell);
    }
    s.pigment = pigment.rgb;
    if (specMask == 1)
    {
        s.mask = pigment.a;
    }
#if UBER_HAS_SMASK
    else if (specMask == 2 || specMask == 3)
    {
        float4 transform = MP_specular_mask_texture_xform;
        s.mask = U_SAMPLE(TEX_SMASK, s.uv * transform.xy + transform.zw).a;
    }
#endif
    else
    {
        s.mask = 1;
    }
    return pigment;
}

#if SC_STATIC
struct CrMaterialLight
{
    float3 diffuse;
    float4 specular;
    float4 env;
    float3 incident;
};

CrMaterialLight cr_material_uber(CrShading s, CrProbe p, CrSun sun, float3 baked, uint mm, bool rotating)
{
    CrMaterialLight light = (CrMaterialLight)0;
    light.env = float4(1, 1, 1, 0);

#if UBER_HAS_ORG
    light.diffuse = baked;
    cr_organism_uber(s, p, sun, light.diffuse, light.specular.rgb, light.env, light.incident);
    return light;
#elif UBER_HAS_CT
    if (p_shader_pc_specular_enabled == 0)
    {
        light.diffuse = cr_diffuse_sh(p, s.n) * s.transfer.x;
        light.env = 0;
        return light;
    }
    float4 coat = cr_cook_parameters_uber(s.uv, rotating);
    float3 tint = MP_specular_tint.rgb;
    float3 f0 = s.pigment * coat.g + MP_fresnel_color.rgb * (1 - coat.g);
    float3 direct = cr_beckmann(s, sun, f0, coat.a);
    float power = cr_shininess(MP_roughness.x);
    if (MP_analytical_anti_shadow_control.x > 0)
        direct *= pow(max(1 - cr_ambient_fraction(p, sun), 1e-6f), 100 * MP_analytical_anti_shadow_control.x);
    CrLobes local = (CrLobes)0;
    if (!MP_no_dynamic_lights.x)
        local = cr_point_lights(s.world, s.n, s.reflected, power, false);
    light.diffuse = local.diffuse + baked * s.transfer.x;
    float3 gloss = cr_integrated_specular_uber(s, p, sun, f0, coat.a);
    float mask = s.mask * coat.r;
    light.incident = gloss * s.transfer.z * tint;
    light.env = float4((coat.b * mask).xxx, coat.a);
    light.specular.rgb = mask * tint * ((local.glossy * f0 + direct) * MP_analytical_specular_contribution.x
                        + max(gloss, 0) * MP_area_specular_contribution.x) * s.transfer.z;
    light.diffuse *= MP_use_material_texture.x ? (1 - coat.r) : MP_diffuse_coefficient.x;
    return light;
#else
    // Standard models: 0 (diffuse_only), 2 (two_lobe_phong), 3 (foliage), 4 (none), 5 (glass), 7 (single_lobe_phong)
    if (mm == 4)
        return light;

    float power = 1;
    float3 phongTint = 1;
    float3 direct = 0;
    float width = 0;
    if (mm == 2)
    {
        cr_phong_parameters_uber(s, power, phongTint);
        direct = cr_phong(dot(s.reflected, sun.dir), power, sun.energy) * phongTint;
        if (MP_analytical_anti_shadow_control.x > 0)
            direct *= pow(1 - cr_ambient_fraction(p, sun), 100 * MP_analytical_anti_shadow_control.x);
    }
    else if (mm == 5 || mm == 7)
    {
        width = MP_roughness.x;
        power = cr_shininess(width);
    }

    CrLobes local = (CrLobes)0;
    if (!MP_no_dynamic_lights.x)
        local = cr_point_lights(s.world, s.n, s.reflected, power, false);
    light.diffuse = local.diffuse + baked * s.transfer.x;

    if (mm == 0 || mm == 3)
    {
        light.incident = 0.282094815 * p.dc;
    }
    else if (mm == 2)
    {
        float3 r = s.reflected;
        float3 gloss = p.dc.r * 0.4231425 - 0.3805236 * mul(p.gradient, r);
#if CR_PASS != 3 && CR_PASS != 4
        [branch] if (MP_order3_area_specular.x)
            gloss -= 0.4018891 * mul(p.mixed, r * r.yzx) + 0.2009446 * mul(p.diagonal, float4(r * r, 1.0 / 3));
#endif
        gloss *= phongTint;
        float mask = s.mask * MP_specular_coefficient.x;
        light.incident = gloss * s.transfer.z;
        light.env = float4((MP_environment_map_specular_contribution.x * mask).xxx, max(0.01, 1.01 - power / 200));
        light.specular.rgb = mask * ((local.glossy + max(direct, 0)) * MP_analytical_specular_contribution.x
                           + max(gloss * MP_area_specular_contribution.x, 0)) * s.transfer.z;
        light.diffuse *= MP_diffuse_coefficient.x;
    }
    else if (mm == 5 || mm == 7)
    {
        light.diffuse = (baked + local.diffuse) * MP_diffuse_coefficient.x;
        float3 gloss = 0;
        if (mm == 5)
        {
            if (MP_area_specular_contribution.x > 0)
                gloss = cr_rough_area(p, s.reflected, width, false);
        }
        else
        {
            gloss = cr_rough_area(p, s.reflected, width, MP_order3_area_specular.x);
        }
        float3 rDirect = 0;
        if (MP_analytical_specular_contribution.x > 0)
            rDirect = cr_rough_sun(dot(sun.dir, s.reflected), width, sun.energy);
        float mask = s.mask * MP_specular_coefficient.x;
        light.specular.rgb = (gloss * MP_area_specular_contribution.x +
                              rDirect * MP_analytical_specular_contribution.x + local.glossy) * mask;
        if (mm == 5)
        {
            float base = MP_fresnel_coefficient.x;
            float fv = max(1 - max(dot(s.n, s.eye), 0), 0.0f);
            float fp = fv > 0 ? pow(fv, MP_fresnel_curve_steepness.x) : (MP_fresnel_curve_steepness.x <= 0 ? 1 : 0);
            float edge = base + (1 - base) * fp + MP_fresnel_curve_bias.x;
            light.specular.a = edge;
            light.env = float4((mask * edge).xxx, width);
            light.incident = p.dc;
        }
        else
        {
            light.specular.rgb *= MP_specular_tint.rgb;
            light.env = float4((mask * MP_environment_map_specular_contribution.x).xxx, width);
            light.incident = gloss * s.transfer.z;
        }
    }
    return light;
#endif
}

#if CR_PASS >= 6 && CR_PASS <= 8
#define CR_PIXEL_ENTRY static_prt_ps
#else
#define CR_PIXEL_ENTRY CR_JOIN(entry_point, _ps)
#endif

CrAccumOut CR_PIXEL_ENTRY(CrLightingVaryings input)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint mm = (w0 >> 9) & 0x7;
    uint envMode = (w0 >> 12) & 0x3;
    bool rotating = ((w0 >> 14) & 1) != 0;
    uint si = w1 & 0xf;
    uint blendMode = (w1 >> 4) & 0x7;
    bool isMultiply = ((w1 >> 9) & 1) != 0;

    CrProbe probe;
    CrSun sun;
    cr_read_probe(input, probe, sun);
    CrShading s;
    float coverage;
    float4 rgba = cr_surface_uber(input, w0, w1, s, coverage);
    float n2 = dot(s.n, s.n);
#if CR_PASS == 4
    if (mm == 2)
    {
        float n4 = n2 * n2;
        sun.energy *= n4 * n4;
    }
    else
    {
        sun.energy *= pow(n2, 8);
    }
#else
    sun.energy *= pow(n2, 8);
#endif
#if CR_PASS == 3 || CR_PASS == 4
    if (n2 < 0.99) s.mask = 0;
#endif
    s.n /= sqrt(max(n2, 1e-12f));
    s.reflected = (dot(s.eye, s.n) * s.n - s.eye) * 2 + s.eye;
#if CR_PASS >= 6 && CR_PASS <= 8
    s.transfer = input.transfer;
#else
    s.transfer = float4(1, 1, 1, dot(input.n.xyz, sun.dir));
#endif
#if CR_PASS == 3 || CR_PASS == 4
    float3 diffuse = cr_diffuse_with_sun(probe, sun, s.n);
#else
    float3 diffuse = cr_diffuse_sh(probe, s.n);
#endif
    CrMaterialLight lit = cr_material_uber(s, probe, sun, diffuse, mm, rotating);
    float3 bloom = 0, env = 0;
    if (!isMultiply && envMode != 0)
        env = sc_environment_uber(s.reflected, lit.env, max(lit.incident, 0.001), bloom, envMode);
    float3 glow = 0;
    if (si != 0)
        glow = sc_emission_uber(s.uv, rgba.rgb, si, rotating) * g_alt_exposure.x;
    float4 color;
    color.a = sc_blend_alpha_uber(coverage, rgba.a, blendMode, isMultiply);
    if (isMultiply)
    {
        color.rgb = (rgba.rgb + glow) * (blendMode == 4 ? 2 : 1);
    }
    else
    {
        if (mm == 5)
        {
            color.rgb = lit.diffuse * rgba.rgb * rgba.a + glow + env + lit.specular.rgb;
            color.a = saturate(lit.specular.a + rgba.a);
        }
        else
        {
            color.rgb = lit.diffuse * rgba.rgb + lit.specular.rgb + glow + env;
        }
#if CR_PASS == 4
        float3 haze = float3(input.uv.zw, input.trans.w);
#else
        float3 haze = input.haze;
#endif
        color.rgb *= input.trans.xyz;
        if (blendMode != 1)
            color.rgb += haze;
        color.rgb *= g_exposure.x;
    }
    bool overrideBloom = (envMode == 3);
    float3 finalBloom = isMultiply ? MP_env_bloom_override_output.rgb : bloom;
    return sc_targets_uber(color, true, true, finalBloom, overrideBloom, blendMode, isMultiply);
}

#else
// Dynamic light (ep 9, 17)
#define CR_T(n) MT_##n
#define CR_S(n) MS_##n
#include "../shader/shadow_filter.hlsli"

#if CR_PASS == 9
#define CR_PIXEL_ENTRY dynamic_light_ps
#else
#define CR_PIXEL_ENTRY dynamic_light_cine_ps
#endif

float3 cr_direct_material_uber(CrShading s, CrSun sun, uint mm, bool rotating)
{
#if UBER_HAS_ORG
    return cr_organism_direct_uber(s, sun);
#else
    float3 result = sun.energy * dot(sun.dir, s.n) * s.pigment;
    if (mm == 1 || mm == 2)
    {
        result *= MP_diffuse_coefficient.x;
        float3 weight = s.mask * MP_specular_coefficient.x * MP_analytical_specular_contribution.x;
        if (mm == 1)
            weight *= MP_specular_tint.rgb;
        if (dot(weight, weight) > 0.0001)
        {
            if (mm == 1)
            {
                float4 coat = cr_cook_parameters_uber(s.uv, rotating);
                float3 f0 = s.pigment * coat.g + MP_fresnel_color.rgb * (1 - coat.g);
                result += cr_beckmann(s, sun, f0, coat.a) * weight;
            }
            else
            {
                float power;
                float3 tint;
                cr_phong_parameters_uber(s, power, tint);
                result += cr_phong(dot(sun.dir, s.reflected), power, sun.energy) * tint * weight;
            }
        }
    }
    return result;
#endif
}

CrAccumOut CR_PIXEL_ENTRY(CrLightingVaryings input)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint mm = (w0 >> 9) & 0x7;
    bool rotating = ((w0 >> 14) & 1) != 0;
    uint blendMode = (w1 >> 4) & 0x7;
    bool isMultiply = ((w1 >> 9) & 1) != 0;

    CrSun sun;
    float4 pos = CR_LIGHT(0, 0);
    float3 delta = pos.xyz - (Camera_Position_PS - input.toEye);
    sun.energy = cr_lookup_light(0, pos, delta, dot(delta, delta), sun.dir);
    float3 shadow = input.shadow.xyz / input.shadow.w;
    sun.energy *= MT_dynamic_light_gel_texture.Sample(MS_dynamic_light_gel_texture, sc_uv_uber(shadow.xy, p_lighting_constant_4, rotating)).rgb;

    CrShading s;
    float coverage;
    float4 rgba = cr_surface_uber(input, w0, w1, s, coverage);
    s.reflected = -normalize(reflect(s.eye, s.n));
    s.transfer.w = 1;
    float3 rgb = cr_direct_material_uber(s, sun, mm, rotating);
    rgb *= pow(dot(s.n, s.n), 8);
    float visibility = 1;
    if (dynamic_light_shadowing)
    {
        if (dot(rgb, rgb) > 0)
            visibility = cr_shadow_filter(shadow);
    }
    return sc_targets_uber(float4(rgb * g_exposure.x * visibility, sc_blend_alpha_uber(coverage, rgba.a, blendMode, isMultiply)),
                           true, false, 0, false, blendMode, isMultiply);
}
#endif
#endif
