#ifndef HUD_BINDINGS_HLSLI
#define HUD_BINDINGS_HLSLI

// DXIL packs the live buffers. Vulkan uses fixed descriptor numbers for each pass.
#ifdef __spirv__
#define HUD_DESCRIPTOR(slot) [[vk::binding(slot, 0)]]
#else
#define HUD_DESCRIPTOR(slot)
#endif

#ifdef pc
#define HUD_BLOCK(name, binding) HUD_DESCRIPTOR(binding) cbuffer name {
#define HUD_END };
#define HUD_FIELD(type, name, slot) type name;
struct HudImage
{
    SamplerState state;
    Texture2D<float4> image;
};

float4 sampleHudImage(HudImage texturePair, float2 uv)
{
    return texturePair.image.Sample(texturePair.state, uv);
}
#define HUD_TEXTURE(name, slot) \
    Texture2D<float4> LocalTexture_##name : register(t##slot); \
    SamplerState LocalSampler_##name : register(s##slot); \
    static HudImage name = { LocalSampler_##name, LocalTexture_##name }
#define HUD_READ(name, uv) name.image.Sample(name.state, uv)
#define HUD_VIEW_READ(name, slot, uv) sampleViewport(name, uv, viewportFlag##slot)
#else
#define HUD_BLOCK(name, binding)
#define HUD_END
#define HUD_FIELD(type, name, slot) type name : register(slot);
#define HUD_TEXTURE(name, slot) sampler2D name : register(s##slot)
float4 sampleHudImage(sampler2D imageSampler, float2 p)
{
    return tex2D(imageSampler, p);
}
#define HUD_READ(name, uv) sampleHudImage(name, uv)
#define HUD_VIEW_READ(name, slot, uv) HUD_READ(name, uv)
#endif

struct CrScreenVertIn
{
    float2 pos : POSITION;
    float2 uv : TEXCOORD0;
    float4 color : COLOR0;
};
struct CrScreenIn
{
    float4 pos : SV_Position;
    float2 uv : TEXCOORD0;
};
struct CrScreenColorIn
{
    float4 pos : SV_Position;
    float2 uv : TEXCOORD0;
    float4 color : TEXCOORD1;
};

#endif
