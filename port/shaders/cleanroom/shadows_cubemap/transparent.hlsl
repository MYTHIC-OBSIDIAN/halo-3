//@generate transparent
#include "explicit_abi.hlsli"

struct TransparentRaster
{
    float4 position : SV_Position;
    float2 uv : TEXCOORD0;
    float4 tint : COLOR0;
};

#ifdef VERTEX_SHADER
TransparentRaster default_vs(float3 coord : POSITION, float2 uv : TEXCOORD0, float4 tint : COLOR0)
{
    TransparentRaster output;
    output.position = project_point(coord);
    output.uv = uv;
    output.tint = tint;
    return output;
}
#else
DECL_IMAGE(basemap_sampler, 0);

CrAccumOut default_ps(TransparentRaster fragment)
{
    return write_accumulation(fragment.tint * READ_IMAGE(basemap_sampler, fragment.uv));
}
#endif
