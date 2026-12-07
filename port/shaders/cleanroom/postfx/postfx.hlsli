#ifndef CLEANROOM_POSTFX_HLSLI
#define CLEANROOM_POSTFX_HLSLI

#ifdef pc
#define PF_POSITION SV_Position
#define PF_TARGET SV_Target
#define PF_PIXEL_POSITION float4
#define PF_RASTER_SEMANTIC SV_Position
#ifdef __spirv__
// Keep the descriptor numbers assigned by shaderpack, including unused buffer slots.
#define PF_BUFFER(name, slot) [[vk::binding(slot, 0)]] cbuffer name
#else
#define PF_BUFFER(name, slot) cbuffer name
#endif
#define PF_TEXTURE(name, slot) Texture2D<float4> LocalTexture_##name : register(t##slot); SamplerState LocalSampler_##name : register(s##slot)
#define PF_READ(name, uv) LocalTexture_##name.Sample(LocalSampler_##name, uv)
#define PF_VIEW_READ(name, slot, uv) PF_READ(name, pf_optional_uv(uv, pf_viewport_##slot))
#define PF_LEVEL(name, uv) LocalTexture_##name.SampleLevel(LocalSampler_##name, uv, 0)
#else
#define PF_POSITION POSITION
#define PF_TARGET COLOR
#define PF_PIXEL_POSITION float2
#define PF_RASTER_SEMANTIC VPOS
#define PF_TEXTURE(name, slot) sampler2D name : register(s##slot)
float4 pf_sample_2d(sampler2D image, float2 uv)
{
    return tex2D(image, uv);
}
#define PF_READ(name, uv) pf_sample_2d(name, uv)
#define PF_VIEW_READ(name, slot, uv) PF_READ(name, uv)
#define PF_LEVEL(name, uv) tex2Dlod(name, float4(uv, 0, 0))
#endif

float2 pf_transform(float2 uv, float4 scaleBias)
{
#if defined(bitmap_rotation) && bitmap_rotation == 1
    float2 relative = uv - scaleBias.zw;
    float sine = sin(scaleBias.x);
    float cosine = cos(scaleBias.x);
    float2 rotated = float2(cosine * relative.x - sine * relative.y, sine * relative.x + cosine * relative.y) * scaleBias.y;
    return rotated + scaleBias.zw;
#else
    return uv * scaleBias.xy + scaleBias.zw;
#endif
}

struct QuadVertex
{
    float2 xy : POSITION;
    float2 uv : TEXCOORD0;
    float4 tint : COLOR0;
};

struct QuadPixel
{
    float4 position : PF_POSITION;
    float2 uv : TEXCOORD0;
};

#ifdef pc
// Each padded pair occupies one vector register in the DX11 ABI.
#define PF_PADDED(type, padtype, name) type name; padtype name##_pad
PF_BUFFER(GlobalPS, 0)
{
#include "../global_pixel_fields.hlsli"
};

#define PF_VIEW_FLAG(slot) static const bool pf_viewport_##slot = (ps_global_is_texture_in_viewport_flags & (1u << slot)) != 0
PF_VIEW_FLAG(0);
PF_VIEW_FLAG(1);
PF_VIEW_FLAG(2);
PF_VIEW_FLAG(3);
PF_VIEW_FLAG(4);
PF_VIEW_FLAG(5);
static const float2 pf_view_origin = ps_global_viewport_top_left_pixel * ps_global_render_pixel_size;

float2 pf_view_uv(float2 uv)
{
    return clamp(pf_view_origin + uv * ps_global_viewport_res_multipliers,
                 ps_global_viewport_bounds_uv.xy, ps_global_viewport_bounds_uv.zw);
}

float2 pf_optional_uv(float2 uv, bool useViewport)
{
    [branch]
    if (useViewport)
        uv = pf_view_uv(uv);
    return uv;
}

// A hardware texel offset is measured in the sampled texture. Within a
// subviewport the offset is measured in render pixels before clamping.
#define PF_OFFSET_READER(fn, name, slot) \
float4 fn(float2 uv, int2 delta) \
{ \
    [branch] \
    if (pf_viewport_##slot) \
        return PF_READ(name, pf_view_uv(uv + delta * ps_global_render_pixel_size)); \
    return LocalTexture_##name.Sample(LocalSampler_##name, uv, delta); \
}
#endif

#if defined(VERTEX_SHADER) && !defined(PF_CUSTOM_VS)
QuadPixel default_vs(QuadVertex vertex)
{
    QuadPixel pixel;
    pixel.position.xy = vertex.xy;
    pixel.position.zw = 1;
    pixel.uv = vertex.uv;
    return pixel;
}
#endif

#endif
