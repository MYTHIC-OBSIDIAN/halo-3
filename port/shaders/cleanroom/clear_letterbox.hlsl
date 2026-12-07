// Cleanroom implementation of clear_letterbox pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"

CrAccumOut default_ps(CrScreenIn input)
{
    CrAccumOut out_rt;
    out_rt.ldr = 0.0f;
    out_rt.hdr = 0.0f;
    return out_rt;
}
#endif
