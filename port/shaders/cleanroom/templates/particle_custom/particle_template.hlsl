#if defined(VERTEX_SHADER) && defined(pc)
#define FX_TEMPLATE_PARTICLE
#include "../../decorators_fx/particle_render.hlsl"
#elif defined(PIXEL_SHADER)
// The ten category_* switches follow the particle render-method tuple.
// Color1 and TEXCOORD2 carry a billboard basis for distortion passes.
#include "../../precision.hlsli"
#include "pixel_slots.hlsli"
#ifndef pc
// The last four Xenos pixel constants are reserved by the particle renderer.
extern float4 particleReserved[4] : register(c252);
#endif

#define PALETTED (category_albedo == 2 || category_albedo == 3 || category_albedo == 5)
#define SEPARATE_ALPHA (category_albedo == 1 || category_albedo == 3 || category_albedo == 4 || category_albedo == 5)
#define SOFT_PARTICLE (category_depth_fade && category_blend_mode != 0)

CR_MAP2D(base_map, 0);
#if PALETTED
CR_MAP2D(palette, 1);
#if SEPARATE_ALPHA
CR_MAP2D(alpha_map, 2);
#endif
#elif SEPARATE_ALPHA
CR_MAP2D(alpha_map, 1);
#endif

struct ParticleSample
{
    float4 pixel : CR_POSITION;
    float4 tint : COLOR0;
    float4 extra : COLOR1;
    float4 frames : TEXCOORD0;
    float4 controls : TEXCOORD1;
    float4 axisAndRow : TEXCOORD2;
};

#if SOFT_PARTICLE || category_specialized_rendering
#ifdef pc
cbuffer MaterialParameters : register(b10)
{
#if SOFT_PARTICLE
    float4 MP_depth_fade_range;
#endif
#if category_specialized_rendering
    float4 MP_screen_constants, MP_distortion_scale;
#endif
};
Texture2D<float4> depth_buffer : register(t18);
#else
float fadeWidth : register(c100);
float3 projectionScale : register(c101);
float warpScale : register(c102);
float3 depthTransform : register(c201);
sampler2D particleDepth : register(s11);
#endif
#endif

#include "pixel_abi.hlsli"
#ifdef pc
#if category_specialized_rendering
static const float4 depthBounds = float4(viewportOrigin + 0.5, viewportOrigin + viewportExtent - 0.5);
#endif
#if SOFT_PARTICLE
static const float fadeWidth = MP_depth_fade_range.x;
#endif
#if category_specialized_rendering
static const float3 projectionScale = MP_screen_constants.xyz;
static const float warpScale = MP_distortion_scale.x;
#endif
#endif

#if SOFT_PARTICLE || category_specialized_rendering
#ifdef pc
cbuffer ParticleRenderPS CR_GLOBAL_SLOT(b23) { float3 depthTransform; };
#endif
float softIntersection(float2 pixel, float z, float width)
{
#if category_specialized_rendering
    pixel *= 2;
#ifdef pc
    pixel = clamp(viewportOrigin + pixel * viewportScale, depthBounds.xy, depthBounds.zw);
#endif
#endif
#ifdef pc
    float sampled = depth_buffer.Load(int3(pixel, 0)).x;
#else
    float4 raw;
    asm {
        tfetch2D raw, pixel, particleDepth, UnnormalizedTextureCoords = true, MinFilter = point, MagFilter = point, MipFilter = point, AnisoFilter = disabled
    };
    float sampled = raw.x;
#endif
    float reversedZ = 1 - sampled;
    float surface = 1 / (depthTransform.x + reversedZ * depthTransform.y);
    return saturate((surface - z) / width);
}
#endif

float remapCoverage(float cutoff, float a)
{
    float pivot = (cutoff + 1) / 2;
#ifdef pc
    return pivot * saturate((a - cutoff) / (pivot - cutoff)) + saturate(a - pivot);
#else
    float invRange = 1 / (pivot - cutoff);
    return pivot * saturate((a - cutoff) * invRange) + saturate(a - pivot);
#endif
}

#if defined(pc) && !PALETTED
#define PARTICLE_BIAS mipBias
#define PARTICLE_FETCH(name, uv, lodBias) MT_##name.SampleBias(MS_##name, uv, lodBias)
#else
#define PARTICLE_BIAS 0
#define PARTICLE_FETCH(name, uv, lodBias) CR_SAMPLE_BIASED(name, uv)
#endif
#if defined(pc) && category_frame_blend && category_albedo == 1
#define SHARED_BILLBOARD_ALPHA 1
#else
#define SHARED_BILLBOARD_ALPHA 0
#endif

float4 spriteColor(float2 frameUV, float2 billboardUV, float paletteRow, float bias)
{
    float4 image = PARTICLE_FETCH(base_map, frameUV, bias);
#if SEPARATE_ALPHA && !SHARED_BILLBOARD_ALPHA
#if category_albedo == 1 || category_albedo == 3
    float opacity = PARTICLE_FETCH(alpha_map, billboardUV, bias).a;
#else
    float opacity = PARTICLE_FETCH(alpha_map, frameUV, bias).a;
#endif
#endif
#if PALETTED
    float2 paletteUV = float2(image.r, paletteRow);
    image = CR_SAMPLE(palette, paletteUV);
#endif
#if SEPARATE_ALPHA && !SHARED_BILLBOARD_ALPHA
    image.a = opacity;
#endif
    return image;
}

PixelTargets default_ps(ParticleSample p)
{
    float bias = PARTICLE_BIAS;
#if category_frame_blend
    float4 nextFrame = spriteColor(p.frames.zw, p.controls.zw, p.axisAndRow.w, bias);
#if SHARED_BILLBOARD_ALPHA
    float sheetAlpha = PARTICLE_FETCH(alpha_map, p.controls.zw, bias).a;
#endif
#endif
    float4 rgba = spriteColor(p.frames.xy, p.controls.zw, p.axisAndRow.w, bias);
#if category_frame_blend
    rgba = lerp(rgba, nextFrame, p.controls.x);
#if SHARED_BILLBOARD_ALPHA
    rgba.a = sheetAlpha;
#endif
#endif
#if SOFT_PARTICLE
    float visibility = softIntersection(p.pixel.xy, p.extra.w, fadeWidth);
#else
    float visibility = 1;
#endif
#if category_specialized_rendering
    float2 local = float2(rgba.x, -rgba.y) * projectionScale.z * p.tint.a * visibility;
    float2 projected = mul(float2x2(p.extra.xy, p.axisAndRow.xy), local) / p.extra.w;
    clip(dot(projected, projected) == 0 ? -1 : 1);
    float2 shift = warpScale * projected;
#if category_specialized_rendering == 2
    clip(softIntersection(p.pixel.xy + shift / 64, p.extra.w, 1) == 0 ? -1 : 1);
#endif
    PixelTargets distortion = (PixelTargets)0;
    distortion.ldr = float4(shift * projectionScale.xy, 0, 1);
    return distortion;
#else
    rgba.a *= visibility;
#if category_black_point
    rgba.a = remapCoverage(p.controls.y, rgba.a);
#endif
    rgba *= p.tint;
#if category_lighting == 1
    float3 axis = normalize(p.axisAndRow.xyz);
    float4 harmonics[10] = {probe0, probe1, probe2, probe3, probe4,
                            probe5, probe6, probe7, probe8, probe9};
    float3 irradiance = projectProbe(axis, harmonics[0].rgb, harmonics[1], harmonics[2],
                                     harmonics[3], harmonics[4], harmonics[5], harmonics[6],
                                     harmonics[7], harmonics[8], harmonics[9]);
    float3 ambient = (0.886227 * harmonics[0].rgb) / 3.14159265;
    rgba.rgb *= lerp(ambient, irradiance, rgba.a);
#endif
#if category_blend_mode == 2
    // Multiply blending interpolates a color factor from white. Keep the HDR
    // additive and emissive paths above and below at full precision.
    cr_half3 multiplier = rgba.rgb;
    cr_half opacity = rgba.a;
    rgba.rgb = lerp((cr_half3)1, multiplier, opacity);
#else
    rgba.rgb += p.extra.rgb;
#endif
    return writeColor(rgba);
#endif
}
#endif
