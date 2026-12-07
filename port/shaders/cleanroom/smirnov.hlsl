// Cleanroom implementation of smirnov vertex and pixel shaders.
//@generate screen
#include "cleanroom_abi.hlsli"

struct CrSmirnovInterp
{
    float4 pos   : SV_Position;
    float2 uv    : TEXCOORD0;
    float4 color : COLOR0;
};

#if defined(VERTEX_SHADER)
CrSmirnovInterp default_vs(CrScreenVertIn vin)
{
    CrSmirnovInterp vout;
    vout.pos   = float4(vin.pos, 0.0f, 1.0f);
    vout.uv    = vin.uv;
    vout.color = vin.color;
    return vout;
}
#endif

#if defined(PIXEL_SHADER)
float4 default_ps(CrSmirnovInterp pin) : SV_Target
{
    float val = pin.uv.y - 0.5f;
    float4 out_rgba = float4(val, 0.0f, 0.0f, 1.0f);
    clip(pin.uv.x - 0.5f);
    return out_rgba;
}
#endif
