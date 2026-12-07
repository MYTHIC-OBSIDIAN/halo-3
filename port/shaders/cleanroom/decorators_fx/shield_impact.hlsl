//@generate rigid
//@generate world
//@generate skinned
#include "vk_binding.hlsli"
#include "fx_platform.hlsli"

struct ShieldSurface
{
    float4 clipPos : SV_Position;
    float4 world : TEXCOORD1;
    float4 pattern : TEXCOORD2;
};

#ifdef VERTEX_SHADER
#include "vertex_compression.hlsli"
#ifdef pc
FX_VK(20) cbuffer ShieldImpactVS { float inflate; };
#define JOINT(row, index) Nodes[index][row]
#else
float inflate : register(c228);
#define JOINT(row, index) Nodes[(int)(index) * 3 + (row)]
#endif
#define FX_KIND_s_world_vertex 1
#define FX_KIND_s_skinned_vertex 2
#define FX_KIND_I(t) FX_KIND_##t
#define FX_KIND(t) FX_KIND_I(t)
ShieldSurface default_vs(float3 pos : POSITION, float2 uv : TEXCOORD0, float3 n : NORMAL,
                         float3 tangent : TANGENT, float3 binormal : BINORMAL
#if FX_KIND(vertex_type) == 2
#ifdef pc
                         , uint4 indices : BLENDINDICES
#else
                         , float4 indices : BLENDINDICES
#endif
                         , float4 weights : BLENDWEIGHT
#endif
)
{
#if FX_KIND(vertex_type) != 1
    float4 local = float4(pos * meshScale.xyz + meshBias.xyz, 1);
    uv = cr_xform_uv(uv, uvTransform);
#if FX_KIND(vertex_type) == 2
#ifdef pc
    weights /= weights.x + weights.y + weights.z + weights.w;
#else
    weights /= dot(weights, 1);
#endif
#endif
    float3 normalOut;
    [unroll] for (int k = 0; k < 3; ++k)
    {
#if FX_KIND(vertex_type) == 2
        float4 basis = JOINT(k, indices.x) * weights.x + JOINT(k, indices.y) * weights.y
                     + JOINT(k, indices.z) * weights.z + JOINT(k, indices.w) * weights.w;
#else
        float4 basis = JOINT(k, 0);
#endif
        pos[k] = dot(local, basis);
        normalOut[k] = dot(n, basis.xyz);
    }
    n = normalize(normalOut);
#endif
    ShieldSurface o;
    o.world = float4(pos + n * inflate, 1);
    o.clipPos = mul(o.world, View_Projection);
    o.pattern = uv.xyxx;
    return o;
}
#endif

#ifdef PIXEL_SHADER
#ifdef pc
FX_VK(21) cbuffer ShieldImpactPS
{
    float4 bounds, strengths, tiling, thresholds[2], overPalette[3], hitPalette[3];
};
#else
float4 strengths : register(c101);
float4 tiling : register(c102);
float4 thresholds[2] : register(c103);
float4 overPalette[3] : register(c105);
float4 hitPalette[3] : register(c108);
#endif
FX_TEX(shield_impact_noise_texture1, 0);
FX_TEX(shield_impact_noise_texture2, 1);

float shield_band(float value, float3 shape)
{
    return max(0, (pow(value, shape.x) - shape.z) * shape.y);
}

CrAccumOut default_ps(ShieldSurface s)
{
    float t = tiling.y * strengths.x;
    float2 a = (s.pattern.xy + t / float2(12, 13)) * tiling.x;
    float2 b = (s.pattern.xy - t / float2(11, 17)) * tiling.x;
    float plasma = 1 - abs(FX_READ(shield_impact_noise_texture1, a).r - FX_READ(shield_impact_noise_texture2, b).r);
    float p = shield_band(plasma, thresholds[0].xyz);
    float q = shield_band(plasma, thresholds[1].xyz);
    float background = 1 - min(1, p + q);
    float3 impact = p * hitPalette[0].rgb + q * hitPalette[1].rgb + background * hitPalette[2].rgb;
    float3 over = p * overPalette[0].rgb + q * overPalette[1].rgb + background * overPalette[2].rgb;
    return fx_accumulate(float4(strengths.y * impact + strengths.z * over, 1) * g_exposure.x);
}
#endif
