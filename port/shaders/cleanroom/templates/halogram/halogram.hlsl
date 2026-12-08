// Pixel permutations use entry_point=<pass> and the seven numeric category_* options
// listed in material_layouts.hlsli. Define pc for DXC. The default is XDK ps_3_0.
// Use <pass>_ps, except static_prt_ps for all PRT passes and dynamic_light_cine_ps
// for the cinematic projector.
#define HG_PASS_albedo 1
#define HG_PASS_static_per_pixel 3
#define HG_PASS_static_per_vertex 4
#define HG_PASS_static_sh 5
#define HG_PASS_static_prt_ambient 6
#define HG_PASS_static_prt_linear 7
#define HG_PASS_static_prt_quadratic 8
#define HG_PASS_dynamic_light 9
#define HG_PASS_static_per_vertex_color 14
#define HG_PASS_dynamic_light_cinematic 17
#define HG_JOIN_INNER(a,b) a##b
#define HG_JOIN(a,b) HG_JOIN_INNER(a,b)
#define HG_PASS HG_JOIN(HG_PASS_,entry_point)
#define HG_STATIC (HG_PASS >= 3 && HG_PASS <= 8)
#define HG_DYNAMIC (HG_PASS == 9 || HG_PASS == 17)
#define HG_FORWARD (category_blend_mode != 0 || category_misc == 1 || category_misc == 2)
#define HG_LOCAL_SURFACE (HG_PASS == 1 || (HG_FORWARD && (!HG_STATIC || category_self_illumination == 4 || category_self_illumination == 7 || category_blend_mode == 3)))

#if HG_PASS == 1
#define HG_SELECT(geometry, lighting, vertexColor, projector) geometry
#elif HG_STATIC
#define HG_SELECT(geometry, lighting, vertexColor, projector) lighting
#elif HG_PASS == 14
#define HG_SELECT(geometry, lighting, vertexColor, projector) vertexColor
#elif HG_DYNAMIC
#define HG_SELECT(geometry, lighting, vertexColor, projector) projector
#else
#error Unknown halogram pixel pass
#endif

#include "../../precision.hlsli"
#include "material.hlsli"
#ifndef pc
#include "globals.hlsli"
#endif
#include "interpolators.hlsli"
#include "surface.hlsli"

#if HG_PASS == 1
HgTargets albedo_ps(HgPixel input)
{
    float2 uv = hgWarp(input.uv);
    float4 paint = hgAlbedo(uv, input.normal.xyz);
#if category_blend_mode == 0
    paint.a = 1;
#endif
    HgTargets gbuffer;
    gbuffer.color = paint;
    gbuffer.auxiliary = float4(input.normal.xyz * 0.5 + 0.5, paint.a);
    return gbuffer;
}
#else
#if HG_PASS == 14 || HG_DYNAMIC
#include "lighting.hlsli"
#endif
#if !HG_DYNAMIC
#include "emission.hlsli"
#endif
#if HG_STATIC
#include "overlay.hlsli"
#endif

float hgAlpha(float4 paint)
{
#if category_blend_mode == 1
    return 0;
#elif category_blend_mode == 3
    return paint.a;
#else
    return 1;
#endif
}

#if HG_STATIC || HG_PASS == 14
#if HG_PASS == 14
#define HG_ENTRY static_per_vertex_color_ps
#elif HG_PASS == 3
#define HG_ENTRY static_per_pixel_ps
#elif HG_PASS == 4
#define HG_ENTRY static_per_vertex_ps
#elif HG_PASS == 5
#define HG_ENTRY static_sh_ps
#else
#define HG_ENTRY static_prt_ps
#endif

#if HG_STATIC
float4 hgStaticLight(float2 pixel, float3x3 basis, float3 toEye, float2 uv, float3 transmission, float3 scatter)
{
    float3 eye = normalize(toEye);
    float3 tangentEye = mul(basis, eye);
    float4 paint;
    float3 normal;
    uv = hgWarp(uv);
#if !defined(pc) && (HG_PASS == 3 || HG_PASS == 4) && !HG_LOCAL_SURFACE && !category_edge_fade && category_self_illumination == 5
    // These two-map emission passes consume neither surface color nor normal.
    paint = 0;
    normal = basis[2];
#else
    hgSurface(uv, pixel, basis[2], paint, normal);
#endif
#if category_edge_fade
    float3 unitNormal = normal / sqrt(max(dot(normal, normal), 1e-12f));
#if !defined(pc) && (HG_PASS == 3 || HG_PASS == 4) && !HG_FORWARD
    float incidence = dot(unitNormal, eye);
#else
    float incidence = dot(eye, unitNormal);
#endif
#else
    float incidence = 0;
#endif
    float3 light = hgEmission(uv, paint.rgb, tangentEye) * g_alt_exposure.x;
    // Halograms have no diffuse response in the static lighting passes.
    light = hgEdgeFade(hgOverlay(light, uv), incidence);
    light *= transmission;
#if category_blend_mode != 1
    light += scatter;
#endif
    return float4(light * g_exposure.x, hgAlpha(paint));
}

HgTargets HG_ENTRY(HgPixel input)
{
#if defined(pc) && HG_PASS == 4
    float3 scatter = float3(input.uv.zw, input.transmission.w);
#else
    float3 scatter = input.scatter;
#endif
    float3x3 frame = float3x3(input.tangent, input.bitangent, input.normal.xyz);
    return hgExpose(hgStaticLight(input.position.xy, frame, input.toEye, input.uv.xy,
                                  input.transmission.rgb, scatter));
}
#else
HgTargets HG_ENTRY(HgPixel input)
{
    input.normal = normalize(input.normal.xyz);
    float4 paint;
#if !HG_FORWARD
    paint = HG_VERTEX_BUFFER(input.position.xy);
#elif !defined(pc) && category_albedo == 2 && category_self_illumination == 8
    paint = hgSolidVolumeColor(input.position.xy);
#elif !defined(pc) && (category_albedo == 2 || category_self_illumination == 4)
    // Solid colors and purely emissive surfaces place the screen read first on Xenos.
    if (!actually_calc_albedo)
        paint = HG_VERTEX_BUFFER(input.position.xy);
    else
        paint = hgAlbedo(input.uv.xy, input.normal);
#else
    if (actually_calc_albedo)
        paint = hgAlbedo(input.uv.xy, input.normal);
    else
        paint = HG_VERTEX_BUFFER(input.position.xy);
#endif
    float3 glow = hgEmission(input.uv.xy, paint.rgb, 0) * g_alt_exposure.x;
    float3 specular;
    float3 lights = hgLocalLights(input.toEye, input.normal, specular);
    float3 light = ((input.irradiance + lights) * paint.rgb + glow) * input.transmission.rgb;
#if category_blend_mode != 1
    light += input.scatter;
#endif
    return hgExpose(float4(light * g_exposure.x, hgAlpha(paint)));
}
#endif
#else
#if HG_PASS == 9
#define HG_ENTRY dynamic_light_ps
#else
#define HG_ENTRY dynamic_light_cine_ps
#endif

HgTargets HG_ENTRY(HgPixel input)
{
    float2 lightUV = hgWarp(input.uv.xy);
    float3 direction;
    float3 incident = hgLight(0, Camera_Position_PS - input.toEye, direction);
    float3 projection = input.projection.xyz / input.projection.w;
    incident *= HG_SAMPLE(dynamic_light_gel_texture,hgCoordinates(projection.xy, hgGelTransform)).rgb;
    float4 paint;
    float3 normal;
    hgSurface(lightUV, input.position.xy, input.normal, paint, normal);
    cr_half3 lightDir = direction, surfaceNormal = normal, albedo = paint.rgb;
    cr_half diffuse = dot(lightDir, surfaceNormal);
    float3 radiance = incident * (diffuse * albedo);
#ifndef pc
    radiance *= pow(dot(normal, normal), 8);
#endif
    float visibility = 1;
    if (dynamic_light_shadowing)
        if (dot(radiance, radiance) > 0)
            visibility = hgShadow(projection);
    return hgExpose(float4(radiance * g_exposure.x * visibility, hgAlpha(paint)));
}
#endif
#endif
