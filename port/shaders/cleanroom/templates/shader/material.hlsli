#ifndef SC_MATERIAL_HLSLI
#define SC_MATERIAL_HLSLI
#include "options.hlsli"

#ifndef pc
#define SV_Target0 COLOR0
#define SV_Target1 COLOR1
#endif
#define SC_MAP(name) SC_TEXTURE(name) SC_TYPED_FIELD(name##_xform,float4)
#ifdef pc
#define SC_P(name) name
#define SC_TYPED_FIELD(name,kind) float4 MP_##name;
#define SC_TEXTURE(name)
#define SC_CUBE(name)
cbuffer MaterialParameters : register(b10)
{
#include "material_fields.hlsli"
};
#undef SC_TYPED_FIELD
#undef SC_TEXTURE
#undef SC_CUBE

#define SC_TEXTURE_AT(type,name,slot) Texture##type<float4> MT_##name : register(t##slot); SamplerState MS_##name : register(s##slot);
#define SC_NUMBERED(type,name,slot) SC_TEXTURE_AT(type,name,slot)
#define SC_TEXTURE(name) SC_NUMBERED(2D,name,__COUNTER__)
#define SC_CUBE(name) SC_NUMBERED(Cube,name,__COUNTER__)
#define SC_VALUE_float(v) v.x
#define SC_VALUE_float3(v) v.xyz
#define SC_VALUE_float4(v) v
#define SC_TYPED_FIELD(name,kind) static kind name = SC_VALUE_##kind(MP_##name);
#define SC_SAMPLE(name,uv) MT_##name.Sample(MS_##name,uv)
#define SC_BIASED(name,uv) sc_biased(MT_##name, MS_##name, uv)
#define SC_LOD(name,uv,lod) MT_##name.SampleLevel(MS_##name,uv,lod)
#else
#include "surface_globals.hlsli"
#include "register_defaults.hlsli"
#define SC_P(name) name
#define SC_TYPED_FIELD(name,kind) kind name PARAM_REGISTER_##name;
#define SC_TEXTURE(name) sampler2D name PARAM_REGISTER_##name;
#define SC_CUBE(name) samplerCUBE name PARAM_REGISTER_##name;
float4 sc_sample(sampler2D source, float2 coords)
{
    return tex2D(source, coords);
}
#define SC_SAMPLE(name,uv) sc_sample(name,uv)
#define SC_BIASED(name,uv) SC_SAMPLE(name,uv)
float4 sc_cube_level(samplerCUBE cube, float3 direction, float mip)
{
    return texCUBElod(cube, float4(direction, mip));
}
#define SC_LOD(name,uv,lod) sc_cube_level(name,uv,lod)

#endif

#include "material_fields.hlsli"
#include "surface_globals.hlsli"
#undef SC_MAP
#undef SC_TYPED_FIELD
#undef SC_TEXTURE
#undef SC_CUBE

float2 sc_uv(float2 uv, float4 transform)
{
#if bitmap_rotation
    float sine = sin(transform.x);
    float cosine = cos(transform.x);
    float2 offset = uv - transform.zw;
    float2 rotated = float2(cosine * offset.x - sine * offset.y, sine * offset.x + cosine * offset.y);
    return transform.y * rotated + transform.zw;
#else
    return uv * transform.xy + transform.zw;
#endif
}
#define SC_UV(name,uv) sc_uv(uv,SC_P(name##_xform))
#define SC_COLOR(name,uv) SC_BIASED(name,SC_UV(name,uv))
#define SC_READ(name,uv) SC_SAMPLE(name,SC_UV(name,uv))
#ifdef pc
float4 sc_biased(Texture2D<float4> tex, SamplerState filterState, float2 coords)
{
    return tex.SampleBias(filterState, coords, ps_global_mip_bias);
}
#endif
static const float sc_detail_gain = 4.59479f;
#endif
