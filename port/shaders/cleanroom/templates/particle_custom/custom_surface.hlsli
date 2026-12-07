// Material-space sampling and geometry-buffer conversion.
float2 materialUV(float2 uv, float4 scaleOffset)
{
    return uv * scaleOffset.xy + scaleOffset.zw;
}
#define CR_UV(name, uv) materialUV(uv, MP_##name##_xform)
#ifdef pc
#define CR_MATERIAL(name, uv) CR_SAMPLE(name, CR_UV(name, uv))
#define CR_BIASED_MATERIAL(name, uv) CR_SAMPLE_BIASED(name, CR_UV(name, uv))
#else
float4 materialFetch(sampler2D image, float2 uv)
{
    return tex2D(image, uv);
}
#define CR_MATERIAL(name, uv) materialFetch(name, CR_UV(name, uv))
#define CR_BIASED_MATERIAL(name, uv) CR_MATERIAL(name, uv)
#endif

#if defined(pc) && category_alpha_test == 2
static const float4 coverageUV = MP_alpha_test_map_xform;
static const float4 modulationUV = MP_multiply_map_xform;
#endif

float cutoutCoverage(float2 uv)
{
#if category_alpha_test == 2
#ifdef pc
    float coverage = CR_SAMPLE(alpha_test_map, materialUV(uv, coverageUV)).a
                   * CR_SAMPLE(multiply_map, materialUV(uv, modulationUV)).a;
#else
    float coverage = CR_MATERIAL(alpha_test_map, uv).a * CR_MATERIAL(multiply_map, uv).a;
#endif
    clip(coverage - 0.5);
    return coverage;
#else
    return 1;
#endif
}

#if CR_LOCAL_SURFACE
float4 surfaceColor(float2 uv, float3 n)
{
#if category_albedo == 10
    float4 mask = CR_MATERIAL(waterfall_base_mask, uv);
    float4 foam = CR_MATERIAL(waterfall_layer0, uv);
    float4 spray = CR_MATERIAL(waterfall_layer1, uv);
    float4 stream = CR_MATERIAL(waterfall_layer2, uv);
    float mixAlpha = MP_transparency_frothy_weight.x * (spray.a + foam.a + stream.a);
    float4 color = float4((foam.rgb * spray.rgb * stream.rgb) * mask.rgb,
                          saturate(mixAlpha + MP_transparency_base_weight.x * mask.a + MP_transparency_bias.x));
#else
    float4 base = CR_BIASED_MATERIAL(base_map, uv);
    float4 detail = CR_BIASED_MATERIAL(detail_map, uv);
    const float detailGain = 4.59479;
#if category_albedo == 6
    float4 overlay = CR_BIASED_MATERIAL(detail_map_overlay, uv);
    float4 grain = (1 - base.a) * detail + base.a * CR_BIASED_MATERIAL(detail_map2, uv);
    float4 color = float4(base.rgb * (detailGain * detailGain) * grain.rgb * overlay.rgb, grain.a * overlay.a);
#else
    float4 color = float4(base.rgb * (detail.rgb * detailGain) * MP_albedo_color.rgb,
                          base.a * detail.a * MP_albedo_color.a);
#endif
#endif
#if defined(pc) && !defined(SC_PORT_RETAIL)
    color.rgb = lerp(color.rgb, MP_debug_tint.rgb, MP_debug_tint.a);
    if (pcAlbedoLighting != 0)
    {
        float a = dot(n, float3(0.68, 0.48, -0.60));
        float b = dot(n, float3(-0.30, -0.70, -0.60));
        color.rgb *= saturate(a) * 1.2 + saturate(-a) * 0.5 + saturate(b) * 0.7 + saturate(-b) * 0.4;
    }
#endif
    return color;
}

#if !CR_VERTEX_COLOR
#ifndef pc
float2 bumpXY(sampler2D image, float2 uv)
{
    float4 raw;
    asm { tfetch2D raw, uv, image, FetchValidOnly = false };
    return raw.xy;
}
#define CR_BUMP(name, uv) bumpXY(name, CR_UV(name, uv))
#else
#define CR_BUMP(name, uv) CR_BIASED_MATERIAL(name, uv).xy
#endif
float3 reconstructTangentNormal(float2 xy)
{
    return normalize(float3(xy, sqrt(1 - min(dot(xy, xy), 1))));
}

float3 surfaceNormal(float2 uv, float3x3 frame)
{
    float3 local = reconstructTangentNormal(CR_BUMP(bump_map, uv));
#if category_bump_mapping == 2
    local.xy += reconstructTangentNormal(CR_BUMP(bump_detail_map, uv)).xy;
    local = normalize(local);
#endif
    return normalize(mul(local, frame));
}
#endif
#endif

#if !CR_VERTEX_COLOR && !CR_ALBEDO
void readSurface(float2 pixel, float2 uv, float3x3 frame, out float4 color, out float3 normal)
{
#if CR_LOCAL_SURFACE
    if (shadeMaterial)
    {
        normal = surfaceNormal(uv, frame);
        color = surfaceColor(uv, normal);
    }
    else
#endif
    {
#ifdef pc
        normal = normal_texture.Load(int3(pixel, 0)).rgb * 2 - 1;
        color = albedo_texture.Load(int3(pixel, 0));
#else
        pixel += tileOrigin.xy;
        float4 packed;
        asm {
            tfetch2D packed, pixel, normal_texture, UnnormalizedTextureCoords = true, MinFilter = point, MagFilter = point, MipFilter = point, AnisoFilter = disabled, FetchValidOnly = false
            tfetch2D color, pixel, albedo_texture, UnnormalizedTextureCoords = true, MinFilter = point, MagFilter = point, MipFilter = point, AnisoFilter = disabled
        };
        normal = packed.rgb * 2 - 1;
#endif
    }
}
#endif

float3 emissiveColor(float2 uv)
{
#if category_self_illumination == 1 && (CR_STATIC || CR_VERTEX_COLOR)
    return (CR_MATERIAL(self_illum_map, uv).rgb * MP_self_illum_color.rgb) * MP_self_illum_intensity.x * alternateExposure.r;
#else
    return 0;
#endif
}

float specularMask(float2 uv, float alpha)
{
#if category_specular_mask == 2 && (CR_DYNAMIC || CR_STATIC)
    return CR_MATERIAL(specular_mask_texture, uv).a;
#elif category_specular_mask == 1
    return alpha;
#else
    return 1;
#endif
}
