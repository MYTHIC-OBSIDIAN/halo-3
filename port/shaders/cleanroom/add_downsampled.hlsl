// Cleanroom implementation of add_downsampled pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(downsampled_sampler, 0);
CR_DECL_SAMPLER_2D(original_sampler, 1);
#else
sampler2D cr_ds_tex   : register(s0);
sampler2D cr_orig_tex : register(s1);
#endif

float3 cr_sample_bilinear_manual(float2 uv)
{
    float2 px = CR_POST_PIXEL_SIZE.xy;
    float2 grid = (uv / px) - 0.5f;
    float2 base_i = floor(grid);

    float4 w;
    w.xy = grid - base_i;
    w.zw = 1.0f - w.xy;
    w = w.zxzx * w.wwyy;

    float2 p00 = (base_i + 0.5f) * px;
    float2 p10 = float2(p00.x + px.x, p00.y);
    float2 p01 = float2(p00.x, p00.y + px.y);
    float2 p11 = float2(p10.x, p01.y);

#if defined(pc)
    return w.x * CR_SAMPLE_2D_REG(downsampled_sampler, 0, p00).rgb
         + w.y * CR_SAMPLE_2D_REG(downsampled_sampler, 0, p10).rgb
         + w.z * CR_SAMPLE_2D_REG(downsampled_sampler, 0, p01).rgb
         + w.w * CR_SAMPLE_2D_REG(downsampled_sampler, 0, p11).rgb;
#else
    return w.x * tex2D(cr_ds_tex, p00).rgb
         + w.y * tex2D(cr_ds_tex, p10).rgb
         + w.z * tex2D(cr_ds_tex, p01).rgb
         + w.w * tex2D(cr_ds_tex, p11).rgb;
#endif
}

float4 default_ps(CrScreenIn input) : SV_Target
{
#if defined(pc)
    float3 base_rgb = CR_SAMPLE_2D_REG(original_sampler, 1, input.uv).rgb;
#else
    float3 base_rgb = tex2D(cr_orig_tex, input.uv).rgb;
#endif
    base_rgb += CR_POST_SCALE.rgb * cr_sample_bilinear_manual(input.uv);
    return float4(base_rgb, 1.0f);
}
#endif
