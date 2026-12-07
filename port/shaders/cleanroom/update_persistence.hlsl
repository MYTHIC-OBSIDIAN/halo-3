// Cleanroom implementation of update_persistence pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(source_sampler, 0);
CR_DECL_SAMPLER_2D(previous_sampler, 1);
#else
sampler2D cr_cur  : register(s0);
sampler2D cr_prev : register(s1);
#endif

static const float CR_PERSIST_DECAY = 0.8f;

float4 default_ps(CrScreenIn input) : SV_Target
{
    float2 uv = input.uv;
    float2 step_px = CR_POST_PIXEL_SIZE.xy;

#if defined(pc)
    #define CR_TAP_PREV(p) CR_SAMPLE_2D_REG(previous_sampler, 1, (p)).rgb
    #define CR_TAP_CUR(p)  CR_SAMPLE_2D_REG(source_sampler,   0, (p)).rgb
#else
    #define CR_TAP_PREV(p) tex2D(cr_prev, (p)).rgb
    #define CR_TAP_CUR(p)  tex2D(cr_cur,  (p)).rgb
#endif

    float3 sum = CR_TAP_PREV(uv);
    uv.x += step_px.x;
    sum += 2.0f * CR_TAP_PREV(uv);
    uv.x += step_px.x;
    sum += 2.0f * CR_TAP_PREV(uv);

    uv.x -= step_px.x * 2.0f;
    uv.y += step_px.y;
    sum += 2.0f * CR_TAP_PREV(uv);
    uv.x += step_px.x;
    sum += 4.0f * CR_TAP_PREV(uv);
    sum += (CR_PERSIST_DECAY * 16.0f) * CR_TAP_CUR(uv);
    uv.x += step_px.x;
    sum += 2.0f * CR_TAP_PREV(uv);

    uv.x -= step_px.x * 2.0f;
    uv.y += step_px.y;
    sum += CR_TAP_PREV(uv);
    uv.x += step_px.x;
    sum += 2.0f * CR_TAP_PREV(uv);
    uv.x += step_px.x;
    sum += CR_TAP_PREV(uv);

    sum /= (16.0f * (1.0f + CR_PERSIST_DECAY));
    return float4(sum, 1.0f);
}
#endif
