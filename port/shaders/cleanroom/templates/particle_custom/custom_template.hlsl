// Select a pass with entry_point and a material with the category_* tuple.
#define CR_CUSTOM_SURFACE
#include "pixel_slots.hlsli"
#include "custom_bindings.hlsli"
#include "custom_surface.hlsli"
#if !CR_ALBEDO
#include "custom_lighting.hlsli"
#endif
#if CR_DYNAMIC
#include "custom_shadow.hlsli"
#endif

struct CustomFragment
{
#if defined(pc) || !CR_ALBEDO
    float4 pixel : CR_POSITION;
#endif
#ifdef pc
#if CR_DYNAMIC
    float4 clip0 : SV_ClipDistance0;
    float2 clip1 : SV_ClipDistance1;
#else
    float clip0 : SV_ClipDistance;
#endif
#endif
#if !defined(pc) && CR_PASS == 5
    float3 uv : TEXCOORD0;
#elif CR_ALBEDO || !defined(pc)
    float2 uv : TEXCOORD0;
#elif CR_VERTEX_PROBE || CR_PASS == 5
    float4 uv : TEXCOORD0;
#else
    float3 uv : TEXCOORD0;
#endif
#if CR_ALBEDO || CR_DYNAMIC
#if defined(pc) && CR_ALBEDO
    float4 normal : TEXCOORD1;
#else
    float3 normal : TEXCOORD1;
#endif
    float3 binormal : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 eye : TEXCOORD4;
#if CR_DYNAMIC
    float4 projected : TEXCOORD5;
#endif
#elif CR_VERTEX_PROBE
    float3 eye : TEXCOORD1;
    float3 tangent : TEXCOORD2;
#ifdef pc
    float4 normal : TEXCOORD3;
#else
    float3 normal : TEXCOORD3;
#endif
    float3 binormal : TEXCOORD4;
    float4 lightR : TEXCOORD5;
    float4 lightG : TEXCOORD6;
    float4 lightB : TEXCOORD7;
    float3 flux : TEXCOORD8;
#else
#if CR_VERTEX_COLOR
    float3 vertexLight : TEXCOORD1;
    float3 eye : TEXCOORD2;
#endif
    float3 normal : TEXCOORD3;
    float3 binormal : TEXCOORD4;
    float3 tangent : TEXCOORD5;
#if CR_LIGHTMAP
#ifdef pc
    float4 lightUV : TEXCOORD6;
#else
    float2 lightUV : TEXCOORD6_centroid;
#endif
    float3 eye : TEXCOORD7;
#elif CR_QUADRATIC
    float3 eye : TEXCOORD6;
#if CR_PASS != 5
    float4 transfer : TEXCOORD7;
#endif
#endif
#endif
#if CR_VERTEX_COLOR || CR_STATIC
#if defined(pc) && CR_VERTEX_PROBE
    float4 transmittance : COLOR0;
#else
    float3 transmittance : COLOR0;
    float3 inscatter : COLOR1;
#endif
#endif
};

#if CR_ALBEDO
struct SurfaceTargets
{
    float4 diffuse : CR_TARGET0;
    float4 normal : CR_TARGET1;
};

SurfaceTargets albedo_ps(CustomFragment f)
{
    float coverage = cutoutCoverage(f.uv.xy);
    float3 n = surfaceNormal(f.uv.xy, float3x3(f.tangent, f.binormal, f.normal.xyz));
    SurfaceTargets g;
    g.diffuse = surfaceColor(f.uv.xy, n);
#if !defined(pc) && category_blend_mode == 0 && !CR_PHONG
    g.diffuse.a = coverage;
#endif
    g.normal = float4(n * 0.5 + 0.5, g.diffuse.a);
    return g;
}
#else
float outputAlpha(float coverage, float materialAlpha)
{
#if category_blend_mode == 3
    return materialAlpha;
#else
    return coverage;
#endif
}

#if CR_VERTEX_COLOR
PixelTargets static_per_vertex_color_ps(CustomFragment f)
{
    float3 n = normalize(f.normal);
    float coverage = cutoutCoverage(f.uv.xy);
    float4 color;
#if CR_LOCAL_SURFACE
    if (shadeMaterial)
        color = surfaceColor(f.uv.xy, n);
    else
#endif
#ifdef pc
        color = albedo_texture.Load(int3(f.pixel.xy, 0));
#else
        color = tex2D(albedo_texture, (f.pixel.xy + tileOrigin.xy + 0.5) / textureSize);
#endif
#if category_self_illumination == 1
    float3 emission = emissiveColor(f.uv.xy);
#endif
    float3 diffuse, unused;
    accumulateLights(cameraWorld - f.eye, n, float3(1, 0, 0), 1, diffuse, unused);
    float3 rgb = (f.vertexLight + diffuse) * color.rgb;
#if category_self_illumination == 1
    rgb += emission;
#endif
    rgb = (rgb * f.transmittance + f.inscatter) * exposure.x;
    return writeColor(float4(max(rgb, 0), outputAlpha(coverage, color.a)));
}
#elif CR_DYNAMIC
#if CR_PASS == 17
#define CR_DYNAMIC_ENTRY dynamic_light_cine_ps
#else
#define CR_DYNAMIC_ENTRY dynamic_light_ps
#endif
PixelTargets CR_DYNAMIC_ENTRY(CustomFragment f)
{
    float coverage = cutoutCoverage(f.uv.xy);
    float3 view = normalize(f.eye);
    float3 direction;
    float3 lamp = localLight(0, cameraWorld - f.eye, direction);
    float3 projected = f.projected.xyz / f.projected.w;
#ifdef pc
    lamp *= CR_SAMPLE(dynamic_light_gel_texture, materialUV(projected.xy, probe4)).rgb;
#else
    lamp *= materialFetch(dynamic_light_gel_texture, materialUV(projected.xy, probe4)).rgb;
#endif
    float4 color;
    float3 n;
    readSurface(f.pixel.xy, f.uv.xy, float3x3(f.tangent, f.binormal, f.normal), color, n);
#ifndef pc
    float edge = pow(dot(n, n), 8);
#endif
    float3 rgb = lamp * dot(direction, n) * color.rgb;
#if CR_PHONG
    rgb *= MP_diffuse_coefficient.x;
    float mask = specularMask(f.uv.xy, color.a);
    float3 strength = mask * MP_specular_coefficient.x * MP_analytical_specular_contribution.x;
    if (dot(strength, strength) > 0.0001)
    {
        GlossLobe lobe = phongLobe(view, n, color.rgb);
        rgb += directHighlight(lobe, -normalize(reflect(view, n)), direction, lamp) * strength;
    }
#endif
#ifndef pc
    rgb *= edge;
#endif
    float visibility = 1;
    if (shadowed)
    {
        if (dot(rgb, rgb) > 0) visibility = shadowVisibility(projected);
    }
    return writeColor(float4(max(rgb * exposure.x * visibility, 0), outputAlpha(coverage, color.a)));
}
#elif CR_STATIC
#if CR_LIGHTMAP
#define CR_BAKED_ENTRY static_per_pixel_ps
#elif CR_VERTEX_PROBE
#define CR_BAKED_ENTRY static_per_vertex_ps
#elif CR_PASS == 5
#define CR_BAKED_ENTRY static_sh_ps
#else
#define CR_BAKED_ENTRY static_prt_ps
#endif
PixelTargets CR_BAKED_ENTRY(CustomFragment f)
{
#if CR_LIGHTMAP
    LightProbe p = textureProbe(f.lightUV.xy);
#elif CR_VERTEX_PROBE
    LightProbe p;
    p.ambient = float3(f.lightR.x, f.lightG.x, f.lightB.x);
    p.gradients = float3x3(f.lightR.wyz, f.lightG.wyz, f.lightB.wyz);
    p.gradients[0].z = -p.gradients[0].z;
    p.gradients[1].z = -p.gradients[1].z;
    p.gradients[2].z = -p.gradients[2].z;
    float3 axis = f.lightR.wyz * 0.212656 + f.lightG.wyz * 0.715158 + f.lightB.wyz * 0.0721856;
    p.sun = normalize(axis * float3(-1, -1, 1));
    p.flux = f.flux;
#else
    LightProbe p;
    p.ambient = probe0.rgb;
    p.gradients = float3x3(probe1.xyz, probe2.xyz, probe3.xyz);
    p.sun = sunDirection.xyz;
    p.flux = sunColor.rgb;
#endif
    float coverage = cutoutCoverage(f.uv.xy);
    float4 color;
    float3 rawNormal;
    readSurface(f.pixel.xy, f.uv.xy, float3x3(f.tangent, f.binormal, f.normal.xyz), color, rawNormal);
    float length2 = dot(rawNormal, rawNormal);
#ifndef pc
    p.flux *= pow(length2, 8);
#endif
    float3 n = rawNormal / sqrt(length2);
    float mask = specularMask(f.uv.xy, color.a);
#if !defined(pc) && !CR_QUADRATIC
    if (length2 < 0.99) mask = 0;
#endif
#if CR_PASS >= 6 && CR_PASS <= 8
    float4 transfer = f.transfer;
#else
    float4 transfer = 1;
#endif
    float3 rgb = bakedLighting(p, f.eye, n, color, mask, transfer) + emissiveColor(f.uv.xy);
#if defined(pc) && CR_VERTEX_PROBE
    float3 fog = float3(f.uv.zw, f.transmittance.w);
#else
    float3 fog = f.inscatter;
#endif
    rgb = (rgb * f.transmittance.xyz + fog) * exposure.x;
    return writeColor(float4(max(rgb, 0), outputAlpha(coverage, color.a)));
}
#else
#error Unsupported custom render pass
#endif
#endif
