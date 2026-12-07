// Cleanroom implementation of ssao_blur (edge-preserving diagonal bilateral filter) pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(depth_sampler, 0);
CR_DECL_SAMPLER_2D(ssao_sampler, 1);
#define CR_DEPTH_TAP(uv, ox, oy) CR_SAMPLE_2D_REG(depth_sampler, 0, (uv) + float2((float)(ox), (float)(oy)) * CR_POST_PIXEL_SIZE.xy).r
#define CR_SSAO_TAP(uv, ox, oy)  CR_SAMPLE_2D_REG(ssao_sampler,  1, (uv) + float2((float)(ox), (float)(oy)) * CR_POST_PIXEL_SIZE.xy).r
#else
sampler2D cr_depth : register(s0);
sampler2D cr_ssao  : register(s1);
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_depth_tap, cr_depth)
CR_DEFINE_OFFSET_FETCH_LINEAR(cr_ssao_tap, cr_ssao)
#define CR_DEPTH_TAP(uv, ox, oy) cr_depth_tap((uv), (ox), (oy)).r
#define CR_SSAO_TAP(uv, ox, oy)  cr_ssao_tap((uv), (ox), (oy)).r
#endif

float cr_filter_diag(float center_ao, float center_depth, float2 uv, float2 d0, float2 d1)
{
    float z0 = CR_DEPTH_TAP(uv, d0.x, d0.y);
    float z1 = CR_DEPTH_TAP(uv, d1.x, d1.y);
    float dz0 = z0 - center_depth;
    float dz1 = center_depth - z1;

    float ao0 = CR_SSAO_TAP(uv, d0.x, d0.y);
    float ao1 = CR_SSAO_TAP(uv, d1.x, d1.y);

    if (abs(1.0f - dz1 / dz0) < 0.5f)
    {
        return (ao0 + ao1 + center_ao * 0.5f) / 2.5f;
    }
    else if (abs(dz0) < abs(dz1))
    {
        return (ao0 + center_ao) / 2.0f;
    }
    else
    {
        return (ao1 + center_ao) / 2.0f;
    }
}

float4 default_ps(CrScreenIn input CR_VPOS_ARG) : SV_Target
{
#if defined(pc)
    float ao = CR_SAMPLE_2D_REG(ssao_sampler, 1, input.uv).r;
    float z  = CR_SAMPLE_2D_REG(depth_sampler, 0, input.uv).r;
#else
    float ao = tex2D(cr_ssao, input.uv).r;
    float z  = tex2D(cr_depth, input.uv).r;
#endif
    float diag0 = cr_filter_diag(ao, z, input.uv, float2(-1.0f, -1.0f), float2(1.0f,  1.0f));
    float diag1 = cr_filter_diag(ao, z, input.uv, float2(-1.0f,  1.0f), float2(1.0f, -1.0f));
    return (diag0 + diag1) * 0.5f;
}
#endif
