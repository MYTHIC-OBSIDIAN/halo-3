// Expand the selected descriptor list once for packed constants, then for textures.
#include "material_layouts.hlsli"

#ifdef pc
#define HG_VECTOR(n,r) float4 MP_##n;
#define HG_SCALAR HG_VECTOR
#define HG_RGB HG_VECTOR
#define HG_COUNT(r) HG_VECTOR(layers_of_4,r)
#define HG_PC_TINT HG_VECTOR(debug_tint,unused)
#define HG_TEXTURE(n,r)
#define HG_COMPARISON(n,r)
cbuffer MaterialParameters : register(b10)
{
    HG_MATERIAL
};
#undef HG_VECTOR
#undef HG_TEXTURE
#undef HG_COMPARISON
#define HG_VECTOR(n,r)
#define HG_RESOURCE(n,kind,r) Texture2D<float4> MT_##n : register(t##r); kind MS_##n : register(s##r);
struct HgImage { SamplerState filter; Texture2D<float4> image; };
struct HgDepthImage { SamplerComparisonState filter; Texture2D<float4> image; };
#define HG_TEXTURE(n,r) HG_RESOURCE(n,SamplerState,r) static HgImage n = {MS_##n, MT_##n};
#define HG_COMPARISON(n,r) HG_RESOURCE(n,SamplerComparisonState,r) static HgDepthImage n = {MS_##n, MT_##n};
HG_MATERIAL
#include "globals.hlsli"
#undef HG_VECTOR
#undef HG_SCALAR
#undef HG_RGB
#undef HG_COUNT
#undef HG_TEXTURE
#undef HG_COMPARISON
#define HG_VECTOR(n,r) static float4 n = MP_##n;
#define HG_SCALAR(n,r) static float n = MP_##n.x;
#define HG_RGB(n,r) static float3 n = MP_##n.xyz;
#define HG_COUNT(r) HG_SCALAR(layers_of_4,r)
#define HG_TEXTURE(n,r)
#define HG_COMPARISON(n,r)
float4 hgRead(HgImage map, float2 coord) { return map.image.Sample(map.filter, coord); }
#define HG_SAMPLE(n,uv) hgRead(n,uv)
#else
#define HG_VECTOR(n,r) float4 n : register(r);
#define HG_SCALAR(n,r) float n : register(r);
#define HG_RGB(n,r) float3 n : register(r);
#define HG_COUNT(r) int layers_of_4 : register(r) : register(i1);
#define HG_PC_TINT
#define HG_TEXTURE(n,r) sampler n : register(s##r);
#define HG_COMPARISON HG_TEXTURE
float4 hgRead(sampler field, float2 coord) { return tex2D(field, coord); }
#define HG_SAMPLE(n,uv) hgRead(n,uv)
#endif
HG_MATERIAL
