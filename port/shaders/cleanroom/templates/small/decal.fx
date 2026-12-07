#if defined(VERTEX_SHADER) && defined(pc)
#define CR_DECAL_VERTEX
#include "../shader/deform.hlsli"

cbuffer DecalVS
{
    float4 sprite;
    float u_tiles : packoffset(c1);
    float v_tiles : packoffset(c2);
    bool pixel_kill_enabled : packoffset(c3);
};

void default_vs(CrMeshVertex v, out float4 position : SV_Position, out float4 coords : TEXCOORD0,
                out float depth : TEXCOORD1, out float3 tangent : TEXCOORD2,
                out float3 bitangent : TEXCOORD3, out float3 normal : TEXCOORD4)
{
    float3x3 basis;
    position = cr_project(v, basis);
    coords.xy = pixel_kill_enabled ? v.uv : saturate(v.uv);
    coords.zw = v.uv * float2(u_tiles, v_tiles) * sprite.zw + sprite.xy;
    depth = position.w;
    tangent = v.t;
    bitangent = v.b;
    normal = v.n;
}
#endif
#ifdef PIXEL_SHADER
#define TPL_DECAL
#include "tpl_abi.hlsli"

#if defined(category_albedo_option_vector_alpha) && TPL_ALBEDO(vector_alpha)
#define DECAL_VECTOR_ALPHA
#endif

#ifndef pc
float fade : register(c32);
#endif
#if !TPL_ALBEDO(emblem_change_color) && !TPL_ALBEDO(change_color)
SAMPLER(2D, base_map);
#endif
#if TPL_ALBEDO(palettized_plus_alpha) || TPL_ALBEDO(diffuse_plus_alpha) || TPL_ALBEDO(diffuse_plus_alpha_mask)
SAMPLER(2D, alpha_map);
#endif
#if TPL_ALBEDO(palettized) || TPL_ALBEDO(palettized_plus_alpha)
SAMPLER(2D, palette);
#endif
#if category_bump_mapping && !category_render_pass
#include "normal_map.hlsli"
#endif
#ifdef DECAL_VECTOR_ALPHA
SAMPLER(2D, vector_map);
PARAM(float4, base_map_xform);
PARAM(float, antialias_tweak);
PARAM(float, vector_sharpness);
#endif
#if TPL_ALBEDO(emblem_change_color)
#include "emblem.hlsli"
#elif TPL_ALBEDO(change_color)
SAMPLER(2D, change_color_map);
PARAM(float3, primary_change_color);
PARAM(float3, secondary_change_color);
PARAM(float3, tertiary_change_color);
#endif
#if category_tinting
PARAM(float4, tint_color);
PARAM(float, intensity);
#if category_tinting == category_tinting_option_partially_modulated
PARAM(float, modulation_factor);
#endif
#endif

struct DecalInput
{
    float4 position : TPL_POSITION;
    TPL_CLIP
    float4 coords : TEXCOORD0;
    float depth : TEXCOORD1;
#if category_bump_mapping
    float3 tangent : TEXCOORD2;
    float3 bitangent : TEXCOORD3;
    float3 normal : TEXCOORD4;
#endif
};

float4 decal_ink(float4 coords)
{
#if TPL_ALBEDO(emblem_change_color)
    return badge_color(coords.zw);
#elif TPL_ALBEDO(change_color)
    float4 mask = TPL_BIASED(change_color_map, coords.zw);
    float3 primary = (1 - mask.r) + mask.r * primary_change_color;
    float3 secondary = (1 - mask.g) + mask.g * secondary_change_color;
    float3 combined = primary * secondary;
    float3 tertiary = (1 - mask.b) + mask.b * tertiary_change_color;
    return float4(combined * tertiary, mask.a);
#elif defined(DECAL_VECTOR_ALPHA)
    float2 uv = coords.zw;
    float3 color = TPL_SAMPLE(base_map, material_uv(uv, base_map_xform)).rgb;
    float distance = TPL_SAMPLE(vector_map, uv).g - 0.5;
    float2 dx = ddx(uv), dy = ddy(uv);
    float footprint = sqrt(dot(dx, dx) + dot(dy, dy));
    float sharpness = min(vector_sharpness, max(1, antialias_tweak / max(footprint, 1e-8)));
    return float4(color, saturate(distance * sharpness + 0.5));
#else
    float bias = TPL_MIP_BIAS;
    float4 sample_color = TPL_BIASED_AT(base_map, coords.zw, bias);
#if TPL_ALBEDO(palettized_plus_alpha) || TPL_ALBEDO(diffuse_plus_alpha)
    float alpha = TPL_BIASED_AT(alpha_map, coords.zw, bias).a;
#elif TPL_ALBEDO(diffuse_plus_alpha_mask)
    float alpha = TPL_BIASED_AT(alpha_map, coords.xy, bias).a;
#endif
#if TPL_ALBEDO(palettized) || TPL_ALBEDO(palettized_plus_alpha)
    float2 row = float2(sample_color.r, 0);
    sample_color = TPL_SAMPLE(palette, row);
#endif
#if TPL_ALBEDO(palettized_plus_alpha) || TPL_ALBEDO(diffuse_plus_alpha) || TPL_ALBEDO(diffuse_plus_alpha_mask)
    sample_color.a = alpha;
#endif
    return sample_color;
#endif
}

float4 faded_decal(float4 ink)
{
#if TPL_BLEND(additive)
    ink.rgb *= fade;
#elif TPL_BLEND(multiply)
    ink.rgb = lerp(1, ink.rgb, fade);
#elif TPL_BLEND(double_multiply)
    ink.rgb = lerp(0.5, ink.rgb, fade);
#endif
#if category_bump_mapping || category_specular || TPL_BLEND(alpha_blend) || category_blend_mode >= category_blend_mode_option_add_src_times_dstalpha
#ifndef DECAL_VECTOR_ALPHA
    ink.a *= fade;
#endif
#endif
#if defined(DECAL_VECTOR_ALPHA)
#if TPL_BLEND(pre_multiplied_alpha) && !category_render_pass
    ink.rgb *= ink.a;
#endif
    ink *= fade;
#elif TPL_BLEND(pre_multiplied_alpha)
    ink.rgb *= ink.a;
    ink.rgb *= fade;
#endif
    return ink;
}

#if category_bump_mapping || category_render_pass
TargetPair default_ps(DecalInput input)
#else
float4 default_ps(DecalInput input) : SV_Target0
#endif
{
    float2 bounds = input.coords.xy;
    clip(float4(bounds, 1 - bounds));
    float4 ink = decal_ink(input.coords);
#if category_tinting
    float weight = 0;
#if category_tinting == category_tinting_option_partially_modulated || category_tinting == category_tinting_option_fully_modulated
    float brightness = (1.0 / 1.7320508) * length(ink.rgb);
#if category_tinting == category_tinting_option_partially_modulated
    weight = modulation_factor * brightness;
#else
    weight = brightness;
#endif
#endif
    ink.rgb *= lerp(tint_color.rgb, 1, weight) * intensity;
#endif
#if category_render_pass
#if TPL_BLEND(additive) || TPL_BLEND(add_src_times_srcalpha)
    ink.rgb *= g_alt_exposure.y;
#elif !TPL_BLEND(multiply) && !TPL_BLEND(double_multiply)
    ink.rgb *= g_exposure.x;
#endif
#endif
    ink = faded_decal(ink);

#if category_render_pass
    return accumulation(ink);
#elif category_bump_mapping
    float3x3 basis = float3x3(input.tangent, input.bitangent, input.normal);
    return surface_buffers(ink, material_normal(input.coords.zw, basis));
#else
    return ink;
#endif
}
#endif
