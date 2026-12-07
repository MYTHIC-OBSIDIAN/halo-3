#include "../shader/deform.hlsli"
#define CR_CORTANA_ATMOSPHERE 1
#include "../shader/atmosphere.hlsli"

cbuffer CortanaFadeVS : register(b10) { float4 fade_noise_map_xform, noise_amount, fade_offset; };
Texture2D<float4> LocalTexture_fade_noise_map : register(t2);
SamplerState LocalSampler_fade_noise_map : register(s2);
struct HologramVertex
{
    float4 position : SV_Position;
    CR_CLIP
    float4 uvDepth : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float3 bitangent : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 toEye : TEXCOORD4;
    float4 transfer : TEXCOORD5;
    float4 distortion : TEXCOORD6;
    float3 extinction : COLOR0;
    float4 scatter : COLOR1;
};

HologramVertex CR_JOIN(entry_point,_vs)(CrMeshVertex v, float visibility : BLENDWEIGHT1)
{
    HologramVertex o;
    float2 plane = (v.location.xy - 0.5) * Position_Compression_Scale.xy;
    o.distortion = float4(dot(v.n, CR_LEFT), dot(v.n, CR_UP), atan2(plane.x, plane.y),
        acos(clamp(v.location.z - 0.5, -1, 1)) * Position_Compression_Scale.z / max(length(Position_Compression_Scale.xy), 1e-8));
    float3x3 basis;
    o.position = cr_project(v, basis);
    CR_SET_CLIP(o);
    o.normal = v.n;
    o.bitangent = v.b;
    o.tangent = v.t;
    o.toEye = CR_EYE - v.location;
    o.uvDepth = float4(v.uv, 0, length(o.toEye));
    float mean = dot(v_lighting_constant_0.rgb, 1.0 / 3);
    float received = max(visibility * mean, 0.01);
    float3 dominant = -normalize(v_lighting_constant_1.xyz + v_lighting_constant_2.xyz + v_lighting_constant_3.xyz);
    o.transfer = float4(received / max(mean * 0.2820948, 0.01), received,
        visibility * 3.5449076, min(dot(v.n, dominant), received));
    cr_atmosphere(CR_EYE, v.location, o.extinction, o.scatter.rgb);
    float2 uv = o.position.xy * fade_noise_map_xform.xy + fade_noise_map_xform.zw;
    uint width, height;
    LocalTexture_fade_noise_map.GetDimensions(width, height);
    float noise = LocalTexture_fade_noise_map.Load(int3(int2(frac(uv) * float2(width, height)), 0)).r;
    o.scatter.w = fade_offset.x + (2 * noise - 1) * noise_amount.x;
    return o;
}
