#include "../shader/passes.hlsli"
#if CR_PASS == 10
#include "../shader/vertex.hlsli"
#else
#include "../shader/deform.hlsli"
#include "../shader/atmosphere.hlsli"

cbuffer FoliageVS
{
    float g_tree_animation_coeff : packoffset(c0);
    float animation_amplitude_horizontal : packoffset(c1);
};

struct FoliageOutput
{
    float4 position : SV_Position;
    float2 uv : TEXCOORD0;
#if CR_PASS == 1
    float4 normal : TEXCOORD1;
#else
    float3 irradiance : TEXCOORD1;
    float3 transmission : COLOR0;
    float3 scatter : COLOR1;
#endif
};

FoliageOutput CR_JOIN(entry_point,_vs)(CrMeshVertex v
#if CR_PASS == 4
    , float4 sun : TEXCOORD3, float4 dc : TEXCOORD4, float4 a : TEXCOORD5
    , float4 b : TEXCOORD6, float4 c : TEXCOORD7
#elif CR_PASS == 6 || CR_PASS == 7
    , float4 transfer : BLENDWEIGHT1
#elif CR_PASS == 8
    , float3 transfer : BLENDWEIGHT1
#endif
)
{
    float3x3 basis;
    cr_project(v, basis);
    // Integer UV tiles identify each leaf cluster. The fractional U coordinate
    // weights its tip while leaving vertices at the stem fixed.
    float tile = floor(v.uv.x) + 3;
    float cluster = tile + 7 * floor(v.uv.y);
    float2 phase = frac(float2(cluster * 0.89501476, tile * 1.8867925) + g_tree_animation_coeff);
    float2 wave = sin((0.25 - abs(phase - 0.5)) * 6.2831853);
    float2 bend = frac(cluster * float2(1.3755158, 2.695418)) - 0.5;
    v.location += float3(bend * wave.y, 0.3 * wave.x) * frac(v.uv.x) * animation_amplitude_horizontal;
    FoliageOutput o;
    o.position = mul(float4(v.location, 1), View_Projection);
    o.uv = v.uv;
#if CR_PASS == 1
    o.normal = float4(v.n, o.position.w);
#else
#if CR_PASS == 4
    float3 energy = sun.rgb * exp2(sun.a * 31.75);
    float3 l0 = dc.rgb * exp2(dc.a * 31.75);
    float3 y = a.rgb * exp2(a.a * 31.75);
    float3 z = -b.rgb * exp2(b.a * 31.75);
    float3 x = c.rgb * exp2(c.a * 31.75);
    float3x3 gradient = transpose(float3x3(x, y, z));
    float3 axis = -mul(float3(0.212656, 0.715158, 0.0721856), gradient);
    // The stored vertical SH coefficient changes sign for the irradiance
    // evaluation. The dominant direction uses the original coefficient.
    axis.z = -axis.z;
    float length2 = dot(axis, axis);
    float incidence = length2 > 0 ? dot(axis * rsqrt(length2), v.n) : 0;
    float3 indirect = 0.886227 * (l0 - 0.2820948 * energy)
                    - 1.023328 * (mul(gradient, v.n) + 0.4886025 * incidence * energy);
    o.irradiance = indirect / 3.14159265 + 0.281 * max(incidence, 0) * energy;
#else
    float3x3 linearProbe = float3x3(v_lighting_constant_1.xyz, v_lighting_constant_2.xyz, v_lighting_constant_3.xyz);
    float3x3 mixed = float3x3(v_lighting_constant_4.xyz, v_lighting_constant_5.xyz, v_lighting_constant_6.xyz);
    float3x4 diagonal = float3x4(v_lighting_constant_7, v_lighting_constant_8, v_lighting_constant_9);
    o.irradiance = max(0, (0.886227 * v_lighting_constant_0.rgb - 1.023328 * mul(linearProbe, v.n)
                    - 0.858086 * mul(mixed, v.n * v.n.yzx)
                    - 0.429043 * mul(diagonal, float4(v.n * v.n, 0.33333333))) / 3.14159265);
#if CR_PASS >= 6 && CR_PASS <= 8
    o.irradiance *= transfer.x;
#endif
#endif
    cr_atmosphere(CR_EYE, v.location, o.transmission, o.scatter);
#endif
    return o;
}
#endif
