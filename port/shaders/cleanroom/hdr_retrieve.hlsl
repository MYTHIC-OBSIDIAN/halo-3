// Cleanroom implementation of hdr_retrieve vertex and pixel shaders.
//@generate screen
#include "cleanroom_abi.hlsli"

#if defined(pc)
CR_DECL_SAMPLER_2D(source_sampler, 0);
#else
sampler2D cr_src : register(s0);
#endif

struct CrHdrPosOnly
{
    float4 pos : SV_Position;
};

#if defined(VERTEX_SHADER)
CrHdrPosOnly default_vs(CrScreenVertIn vin)
{
    CrHdrPosOnly vout;
    vout.pos.xy = vin.pos;
    vout.pos.z  = 0.5f;
    vout.pos.w  = 1.0f;
    return vout;
}
#endif

#if defined(PIXEL_SHADER)
float4 default_ps(CrHdrPosOnly pin CR_VPOS_ARG) : SV_Target
{
    float2 spos = CR_VPOS_XY(pin);
#if defined(pc)
    float sample_val = -CR_SAMPLE_2D(source_sampler, float2(0.5f, 0.5f)).r;
#else
    float sample_val = -tex2D(cr_src, float2(0.5f, 0.5f)).r;
#endif
    float threshold_idx = (sample_val + 8.0f) / 24.0f * 256.0f * 256.0f;
    float pixel_idx = spos.y * 256.0f + spos.x;
    clip(threshold_idx - pixel_idx);
    return 1.0f;
}
#endif
