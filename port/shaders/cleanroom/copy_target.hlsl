// Cleanroom implementation of copy_target pixel shader (LDR/HDR combine + cubic tone curve).
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
cbuffer CopyTargetPS
{
    float4 intensity;
    float4 tone_curve_constants;
};
CR_DECL_SAMPLER_2D(surface_sampler, 0);
CR_DECL_SAMPLER_2D(dark_surface_sampler, 1);
CR_DECL_SAMPLER_2D(bloom_sampler, 2);
CR_DECL_SAMPLER_2D(bling_sampler, 3);
CR_DECL_SAMPLER_2D(persist_sampler, 4);
#else
float4 intensity            : register(c2);
float4 tone_curve_constants : register(c3);
sampler2D cr_ldr_tex        : register(s0);
sampler2D cr_hdr_tex        : register(s1);
sampler2D cr_bloom_tex      : register(s2);
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float4 ldr_texel = CR_SAMPLE_2D_REG(surface_sampler, 0, input.uv);
    float4 hdr_texel = CR_SAMPLE_2D_REG(dark_surface_sampler, 1, input.uv);
    float3 base_rgb  = max(ldr_texel, hdr_texel).rgb;

    float3 bloom_rgb   = CR_SAMPLE_2D_REG(bloom_sampler,   2, input.uv).rgb;
    float3 bling_rgb   = CR_SAMPLE_2D_REG(bling_sampler,   3, input.uv).rgb;
    float3 persist_rgb = CR_SAMPLE_2D_REG(persist_sampler, 4, input.uv).rgb;

    float3 composite = intensity.x * base_rgb
                     + intensity.y * bloom_rgb
                     + intensity.z * bling_rgb
                     + intensity.w * persist_rgb;
#else
    float4 ldr_texel = tex2D(cr_ldr_tex, input.uv);
    float4 hdr_texel = tex2D(cr_hdr_tex, input.uv);
    float3 base_rgb  = max(ldr_texel, hdr_texel).rgb;

    float4 bloom_tap;
    float2 uv = input.uv;
    asm {
        tfetch2D bloom_tap, uv, cr_bloom_tex, MagFilter = linear, MinFilter = linear, OffsetX = 0, OffsetY = 0
    };
    float3 composite = base_rgb * intensity.x + bloom_tap.rgb * intensity.y;
#endif

    float3 x  = min(composite, tone_curve_constants.xxx);
    x         = max(x, 1e-9f);
    float3 x2 = x * x;
    float3 x3 = x2 * x;

    float4 out_rgba;
    out_rgba.rgb = x * tone_curve_constants.y + x2 * tone_curve_constants.z + x3 * tone_curve_constants.w;
    out_rgba.a   = 1.0f;
    return out_rgba;
}
#endif
