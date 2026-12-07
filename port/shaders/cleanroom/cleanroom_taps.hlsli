#ifndef CLEANROOM_TAPS_HLSLI
#define CLEANROOM_TAPS_HLSLI

// A Xenos fetch can override the min/mag filter of its bound sampler. The
// texture offset is in texels of this image, including when another image
// in the pass has a different resolution.
#define CR_LINEAR_TEXTURE(name, reg) \
    Texture2D<float4> LocalTexture_##name : register(t##reg); \
    SamplerState LinearSampler_##name : register(s##reg)
#define CR_LINEAR_TAP(name, uv, x, y) \
    LocalTexture_##name.Sample(LinearSampler_##name, (uv), int2(x, y))

#endif
