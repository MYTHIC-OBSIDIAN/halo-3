// Cleanroom particle pixel ubershader (compiled per output-target / distortion bucket).
// Matches templates/particle_custom/particle_template.hlsl bit-for-bit using MP_uber_opts.
#include "../../precision.hlsli"
#include "../particle_custom/pixel_slots.hlsli"

#if UBER_RENDER_TARGETS
#define category_render_targets 1
#else
#define category_render_targets 0
#endif

CR_MAP2D(base_map, 0);
CR_MAP2D(palette, 1);
CR_MAP2D(alpha_map, 2);

Texture2D<float4> depth_buffer : register(t18);

cbuffer MaterialParameters : register(b10)
{
    uint4 MP_uber_opts;
    float4 MP_depth_fade_range;
#if UBER_PARTICLE_DISTORT
    float4 MP_screen_constants;
    float4 MP_distortion_scale;
#endif
};

#include "../particle_custom/pixel_abi.hlsli"

cbuffer ParticleRenderPS CR_GLOBAL_SLOT(b23) { float3 depthTransform; };

struct ParticleSample
{
    float4 pixel : CR_POSITION;
    float4 tint : COLOR0;
    float4 extra : COLOR1;
    float4 frames : TEXCOORD0;
    float4 controls : TEXCOORD1;
    float4 axisAndRow : TEXCOORD2;
};

#if UBER_PARTICLE_DISTORT
static const float4 depthBounds = float4(viewportOrigin + 0.5, viewportOrigin + viewportExtent - 0.5);
static const float3 projectionScale = MP_screen_constants.xyz;
static const float warpScale = MP_distortion_scale.x;
#endif

float softIntersection(float2 pixel, float z, float width)
{
#if UBER_PARTICLE_DISTORT
    pixel *= 2;
    pixel = clamp(viewportOrigin + pixel * viewportScale, depthBounds.xy, depthBounds.zw);
#endif
    float sampled = depth_buffer.Load(int3(pixel, 0)).x;
    float reversedZ = 1 - sampled;
    float surface = 1 / (depthTransform.x + reversedZ * depthTransform.y);
    return saturate((surface - z) / width);
}

float remapCoverage(float cutoff, float a)
{
    float pivot = (cutoff + 1) / 2;
    return pivot * saturate((a - cutoff) / (pivot - cutoff)) + saturate(a - pivot);
}

float4 spriteColor(float2 frameUV, float2 billboardUV, float paletteRow,
                   uint albedo, bool paletted, bool sepAlpha, bool sharedBillboardAlpha)
{
    float4 image = MT_base_map.SampleBias(MS_base_map, frameUV, mipBias);
    float opacity = image.a;
    if (sepAlpha && !sharedBillboardAlpha)
    {
        float2 alphaUV = (albedo == 1 || albedo == 3) ? billboardUV : frameUV;
        opacity = MT_alpha_map.SampleBias(MS_alpha_map, alphaUV, mipBias).a;
    }
    if (paletted)
    {
        float2 paletteUV = float2(image.r, paletteRow);
        image = CR_SAMPLE(palette, paletteUV);
    }
    if (sepAlpha && !sharedBillboardAlpha)
    {
        image.a = opacity;
    }
    return image;
}

PixelTargets writeColorUber(float4 color, uint blendMode)
{
    PixelTargets result;
    if (blendMode == 2 || blendMode == 4)
    {
        result.ldr = color * exposure.w;
#if !UBER_RENDER_TARGETS
        result.hdr = color * exposure.z;
#endif
    }
    else
    {
        if (blendMode == 10)
            color.rgb *= color.a;
        result.ldr = float4(color.rgb, color.a * exposure.w);
#if !UBER_RENDER_TARGETS
        result.hdr = float4(color.rgb / exposure.y, color.a * exposure.z);
#endif
    }
    if (gammaLdr) result.ldr.rgb = encodeGamma(result.ldr.rgb);
#if !UBER_RENDER_TARGETS
    if (gammaHdr) result.hdr.rgb = encodeGamma(result.hdr.rgb);
#endif
    return result;
}

PixelTargets default_ps(ParticleSample p)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint albedo = w0 & 0xf;
    uint blendMode = (w0 >> 4) & 0xf;
    uint specRend = (w0 >> 8) & 0x3;
    uint lighting = (w0 >> 10) & 0x3;
    bool softParticle = (w1 & 1) != 0;
    bool blackPoint = (w1 & 2) != 0;
    bool frameBlend = (w1 & 4) != 0;

    bool paletted = (albedo == 2 || albedo == 3 || albedo == 5);
    bool sepAlpha = (albedo == 1 || albedo == 3 || albedo == 4 || albedo == 5);
    bool sharedBillboardAlpha = frameBlend && (albedo == 1);

    float4 nextFrame = (float4)0;
    float sheetAlpha = 1;
    if (frameBlend)
    {
        nextFrame = spriteColor(p.frames.zw, p.controls.zw, p.axisAndRow.w,
                                albedo, paletted, sepAlpha, sharedBillboardAlpha);
        if (sharedBillboardAlpha)
            sheetAlpha = MT_alpha_map.SampleBias(MS_alpha_map, p.controls.zw, mipBias).a;
    }
    float4 rgba = spriteColor(p.frames.xy, p.controls.zw, p.axisAndRow.w,
                              albedo, paletted, sepAlpha, sharedBillboardAlpha);
    if (frameBlend)
    {
        rgba = lerp(rgba, nextFrame, p.controls.x);
        if (sharedBillboardAlpha)
            rgba.a = sheetAlpha;
    }

    float visibility = 1;
    if (softParticle)
        visibility = softIntersection(p.pixel.xy, p.extra.w, MP_depth_fade_range.x);

#if UBER_PARTICLE_DISTORT
    float2 local = float2(rgba.x, -rgba.y) * projectionScale.z * p.tint.a * visibility;
    float2 projected = mul(float2x2(p.extra.xy, p.axisAndRow.xy), local) / p.extra.w;
    clip(dot(projected, projected) == 0 ? -1 : 1);
    float2 shift = warpScale * projected;
    if (specRend == 2)
        clip(softIntersection(p.pixel.xy + shift / 64, p.extra.w, 1) == 0 ? -1 : 1);
    PixelTargets distortion = (PixelTargets)0;
    distortion.ldr = float4(shift * projectionScale.xy, 0, 1);
    return distortion;
#else
    rgba.a *= visibility;
    if (blackPoint)
        rgba.a = remapCoverage(p.controls.y, rgba.a);
    rgba *= p.tint;
    if (lighting == 1)
    {
        float3 axis = normalize(p.axisAndRow.xyz);
        float4 harmonics[10] = {probe0, probe1, probe2, probe3, probe4,
                                probe5, probe6, probe7, probe8, probe9};
        float3 irradiance = projectProbe(axis, harmonics[0].rgb, harmonics[1], harmonics[2],
                                         harmonics[3], harmonics[4], harmonics[5], harmonics[6],
                                         harmonics[7], harmonics[8], harmonics[9]);
        float3 ambient = (0.886227 * harmonics[0].rgb) / 3.14159265;
        rgba.rgb *= lerp(ambient, irradiance, rgba.a);
    }
    if (blendMode == 2)
    {
        cr_half3 multiplier = rgba.rgb;
        cr_half opacity = rgba.a;
        rgba.rgb = lerp((cr_half3)1, multiplier, opacity);
    }
    else
    {
        rgba.rgb += p.extra.rgb;
    }
    return writeColorUber(rgba, blendMode);
#endif
}
