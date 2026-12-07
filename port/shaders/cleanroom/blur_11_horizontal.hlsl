// Cleanroom implementation of blur_11_horizontal (5-tap bilinear binomial-10 blur) pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"
#include "precision.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(target_sampler, 0);
#define CR_BLUR_TAP(uv) CR_SAMPLE_2D(target_sampler, uv)
#else
sampler2D cr_target : register(s0);
#define CR_BLUR_TAP(uv) tex2D(cr_target, uv)
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    static const float2 taps[5] = {
        float2(-4.1f, 0.5f),
        float2(-2.3f, 0.5f),
        float2(-0.5f, 0.5f),
        float2( 1.3f, 0.5f),
        float2( 3.1f, 0.5f)
    };
    float2 px = CR_POST_PIXEL_SIZE.xy;
    // These integer binomial weights are exactly representable at either precision.
    static const cr_half weights[5] = {10, 120, 252, 120, 10};
    float4 sum = 0;
    [unroll] for (int i = 0; i < 5; ++i)
    {
        float4 color = CR_BLUR_TAP(input.uv + taps[i] * px);
        sum += weights[i] * color;
    }
    return sum / 512.0;
}
#endif
