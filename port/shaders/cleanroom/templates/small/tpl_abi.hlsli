// Template stages are compiled through an option wrapper. On PC shaderpack
// scans the declarations, reflects the live set, then supplies packed aliases.
#ifndef SMALL_TPL_ABI
#define SMALL_TPL_ABI

#define TPL_PASS_albedo 1
#define TPL_PASS_static_sh 5
#define TPL_PASS_active_camo 12
#define TPL_PASS_NAME_I(n) TPL_PASS_##n
#define TPL_PASS_NAME(n) TPL_PASS_NAME_I(n)
#define TPL_PASS TPL_PASS_NAME(entry_point)

// shaderpack supplies the selected index and the named indices from the tag.
#ifdef category_blend_mode
#define TPL_BLEND(mode) (category_blend_mode == category_blend_mode_option_##mode)
#else
#define TPL_BLEND(mode) 0
#endif
#define TPL_ALBEDO(mode) (category_albedo == category_albedo_option_##mode)

#if defined(PARAM_ALLOC_PREPROCESS)
#define PARAM(t, id) ___PARAM___(t id)
#define SAMPLER(kind, id) ___SAMPLER___(kind id)
#elif defined(pc)
#define PARAM(t, id) static const t id = ___##id
#define SAMPLER(kind, id)
#else
#define PARAM(t, id) t id PARAM_REGISTER_##id
#define SAMPLER(kind, id) sampler id PARAM_REGISTER_##id
#endif

#ifdef pc
#define TPL_POSITION SV_Position
#define TPL_CLIP float clip_distance : SV_ClipDistance;
#define TPL_MIP_BIAS ps_global_mip_bias
#define TPL_BIASED_AT(id, uv, bias) id.t.SampleBias(id.s, uv, bias)
#define TPL_BIASED(id, uv) sample_biased(id.t, id.s, uv)
#define TPL_SAMPLE(id, uv) id.t.Sample(id.s, uv)
#define TPL_CUBE_LOD(id, ray, lod) id.t.SampleLevel(id.s, ray, lod)
#else
#ifdef PS_VPOS
#define TPL_POSITION VPOS
#else
#define TPL_POSITION POSITION
#endif
#define TPL_CLIP
float4 sample_material(sampler map, float2 uv)
{
    return tex2D(map, uv);
}
#define TPL_MIP_BIAS 0
#define TPL_BIASED_AT(id, uv, bias) sample_material(id, uv)
#define TPL_BIASED(id, uv) sample_material(id, uv)
#define TPL_SAMPLE(id, uv) sample_material(id, uv)
#define TPL_CUBE_LOD(id, ray, lod) texCUBElod(id, float4(ray, lod))
#endif

// Vulkan auto-allocation in the reference reserves slots even for stripped
// buffers. The three template layouts therefore have different buffer indices.
#ifdef __spirv__
#define TPL_BIND(n) [[vk::binding(n, 0)]]
#else
#define TPL_BIND(n)
#endif
#if defined(TPL_DECAL)
#define TPL_EXPOSURE_SLOT 11
#define TPL_MISC_SLOT 14
#elif defined(TPL_CONTRAIL)
#define TPL_EXPOSURE_SLOT 9
#define TPL_MISC_SLOT 12
#else
#define TPL_EXPOSURE_SLOT 8
#define TPL_MISC_SLOT 11
#endif

#ifdef pc
#include "../../tpl_buffers.fx"

float4 sample_biased(Texture2D<float4> map, SamplerState state, float2 uv)
{
    return map.SampleBias(state, uv, ps_global_mip_bias);
}
#else
float4 g_exposure : register(c0);
float4 g_alt_exposure : register(c12);
bool LDR_gamma2 : register(b14);
bool HDR_gamma2 : register(b15);
#endif

float2 material_uv(float2 uv, float4 scale_offset)
{
    return uv * scale_offset.xy + scale_offset.zw;
}

struct TargetPair
{
    float4 first : SV_Target0;
    float4 second : SV_Target1;
};

float3 encode_gamma(float3 value)
{
#ifdef pc
    return value <= 0 ? 0 : sqrt(value);
#else
    return sqrt(value);
#endif
}

TargetPair accumulation(float4 rgba)
{
    TargetPair dst;
#if TPL_BLEND(multiply) || TPL_BLEND(double_multiply)
    float4 ldr = rgba * g_exposure.w;
    float4 hdr = rgba * g_exposure.z;
    dst.first = ldr;
    dst.second = hdr;
#else
#if TPL_BLEND(pre_multiplied_alpha)
    rgba.rgb *= rgba.a;
#endif
    dst.first = float4(rgba.rgb, rgba.a * g_exposure.w);
    dst.second = float4(rgba.rgb / g_exposure.y, rgba.a * g_exposure.z);
#endif
#if !defined(TPL_DECAL) || (!TPL_BLEND(multiply) && !TPL_BLEND(double_multiply))
    if (LDR_gamma2) dst.first.rgb = encode_gamma(dst.first.rgb);
    if (HDR_gamma2) dst.second.rgb = encode_gamma(dst.second.rgb);
#endif
    return dst;
}

TargetPair surface_buffers(float4 rgba, float3 normal)
{
    TargetPair dst;
    float4 encoded = float4(normal * 0.5 + 0.5, rgba.a);
    dst.first = rgba;
    dst.second = encoded;
    return dst;
}
#endif
