// Cleanroom implementation of Halo 3 decal render-method template (diffuse_only permutations).
// Supports:
//   - CR_DECAL_POST_LIGHTING=0, CR_DECAL_MULTIPLY=0  (decal_templates\_0_0_0_0_0_0)
//   - CR_DECAL_POST_LIGHTING=1, CR_DECAL_MULTIPLY=1  (decal_templates\_0_2_1_0_0_0)
#include "cleanroom_abi.hlsli"

#ifndef CR_DECAL_POST_LIGHTING
#define CR_DECAL_POST_LIGHTING 0
#endif

#ifndef CR_DECAL_MULTIPLY
#define CR_DECAL_MULTIPLY 0
#endif

#if defined(pc)
cbuffer MaterialParameters : register(b10)
{
#if CR_DECAL_MULTIPLY
    float4 MP_fade;
#else
    float4 MP__empty;
#endif
};

Texture2D<float4> MT_base_map : register(t0);
SamplerState      MS_base_map : register(s0);
#else
sampler2D cr_base_map : register(s2);
#if CR_DECAL_MULTIPLY
float cr_fade : register(c32);
#endif
#endif

struct CrDecalFragIn
{
    float4 clip_pos : SV_Position;
    float4 uv_pair  : TEXCOORD0; // .xy = bounds [0..1], .zw = texture UV
    float  unused   : TEXCOORD1;
};

#if !defined(pc)
float4 cr_fetch_decal_2d(float2 uv)
{
    return tex2D(cr_base_map, uv);
}
#endif

#if CR_DECAL_POST_LIGHTING
CrAccumOut default_ps(CrDecalFragIn pin)
{
    clip(float4(pin.uv_pair.xy, 1.0f - pin.uv_pair.xy));
#if defined(pc)
    float4 base_rgba = MT_base_map.SampleBias(MS_base_map, pin.uv_pair.zw, ps_global_mip_bias);
    float fade_val = MP_fade.x;
#else
    float4 base_rgba = cr_fetch_decal_2d(pin.uv_pair.zw);
    float fade_val = cr_fade;
#endif

#if CR_DECAL_MULTIPLY
    base_rgba.rgb = (base_rgba.rgb - 1.0f) * fade_val + 1.0f;
#endif

    CrAccumOut out_rt;
    out_rt.ldr = base_rgba * g_exposure.w;
    out_rt.hdr = base_rgba * g_exposure.z;
    return out_rt;
}
#else
float4 default_ps(CrDecalFragIn pin) : SV_Target0
{
    clip(float4(pin.uv_pair.xy, 1.0f - pin.uv_pair.xy));
#if defined(pc)
    float4 base_rgba = MT_base_map.SampleBias(MS_base_map, pin.uv_pair.zw, ps_global_mip_bias);
#else
    float4 base_rgba = cr_fetch_decal_2d(pin.uv_pair.zw);
#endif

    return base_rgba;
}
#endif
