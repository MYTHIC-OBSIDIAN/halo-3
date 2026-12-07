// Cleanroom implementation of horizontal_gaussian_blur (11-tap binomial-10 blur) pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(target_sampler, 0);
#define CR_TAP(p) CR_SAMPLE_2D(target_sampler, (p)).rgb
#else
sampler2D cr_target : register(s0);
#define CR_TAP(p) tex2D(cr_target, (p)).rgb
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    static const float weights[11] = {
        1.0f / 1024.0f,  10.0f / 1024.0f,  45.0f / 1024.0f, 120.0f / 1024.0f,
        210.0f / 1024.0f, 252.0f / 1024.0f, 210.0f / 1024.0f, 120.0f / 1024.0f,
        45.0f / 1024.0f,  10.0f / 1024.0f,   1.0f / 1024.0f
    };
    float2 uv = input.uv;
    uv.x -= 5.0f * CR_POST_PIXEL_SIZE.x;

    float3 sum = weights[0] * CR_TAP(uv);
    [unroll]
    for (int i = 1; i < 11; ++i)
    {
        uv.x += CR_POST_PIXEL_SIZE.x;
        sum += weights[i] * CR_TAP(uv);
    }
    return float4(sum, 1.0f);
}
#endif
