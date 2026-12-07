// Cleanroom implementation of sky_dome_simple vertex and pixel shaders.
#include "cleanroom_abi.hlsli"

struct CrSkyVertIn
{
    float3 pos    : POSITION;
    float3 tint   : TEXCOORD0;
    float3 normal : NORMAL;
};

struct CrSkyVertOut
{
    float4 clip_pos : SV_Position;
    float3 tint     : TEXCOORD0;
    float3 dir      : TEXCOORD1;
};

#if defined(VERTEX_SHADER)
#if defined(pc)
float3 cr_transform_point(float4 pt, float4 basis[3])
{
    return float3(dot(pt, basis[0]), dot(pt, basis[1]), dot(pt, basis[2]));
}
#endif

CrSkyVertOut default_vs(CrSkyVertIn vin)
{
    CrSkyVertOut vout;

    float4 local_pt = float4(vin.pos, 1.0f);
    float4 world_pt;
#if defined(pc)
    world_pt.xyz = cr_transform_point(local_pt, Nodes[0]);
#else
    world_pt.x = dot(local_pt, Nodes[0]);
    world_pt.y = dot(local_pt, Nodes[1]);
    world_pt.z = dot(local_pt, Nodes[2]);
#endif
    world_pt.w = 1.0f;

    vout.clip_pos = mul(world_pt, View_Projection);
    vout.tint     = vin.tint;
    vout.dir      = normalize(vin.pos);
    return vout;
}
#endif

#if defined(PIXEL_SHADER)
CrAccumOut default_ps(CrSkyVertOut pin)
{
    float4 radiance = float4(pin.tint * g_exposure.rrr, 1.0f);

    float3 sun_glow = pow(max(dot(p_lighting_constant_0.xyz, normalize(pin.dir)), 0.0f), p_lighting_constant_0.w) * p_lighting_constant_1.rgb;
    radiance.rgb += sun_glow;

    return cr_encode_accum_mrt(radiance);
}
#endif
