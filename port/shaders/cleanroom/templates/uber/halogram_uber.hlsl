// Cleanroom halogram pixel ubershader (compiled per entry point: 1, 3, 4, 5, 6/7/8, 9, 14, 17).
// Matches templates/halogram/halogram.hlsl bit-for-bit using MP_uber_opts.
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
#define HG_JOIN_INNER(a, b) a##b
#define HG_JOIN(a, b) HG_JOIN_INNER(a, b)
#define HG_PASS HG_JOIN(HG_PASS_, entry_point)
#define HG_STATIC (HG_PASS >= 3 && HG_PASS <= 8)
#define HG_DYNAMIC (HG_PASS == 9 || HG_PASS == 17)

#include "../../precision.hlsli"

// Material textures (max 11 samplers, <= 16 mobile limit):
//   u2d_0..u2d_3 : albedo (base_map, detail_map, detail_map2, detail_map_overlay)
//   u2d_4        : warp_map
//   u2d_5..u2d_7 : self_illum (self_illum_map / alpha_mask_map, self_illum_detail_map / noise_map_a, noise_map_b)
//   u2d_8..u2d_10: overlay (overlay_map, overlay_detail_map, overlay_multiply_map)
Texture2D<float4> MT_u2d_0 : register(t0);
SamplerState MS_u2d_0 : register(s0);
Texture2D<float4> MT_u2d_1 : register(t1);
SamplerState MS_u2d_1 : register(s1);
Texture2D<float4> MT_u2d_2 : register(t2);
SamplerState MS_u2d_2 : register(s2);
Texture2D<float4> MT_u2d_3 : register(t3);
SamplerState MS_u2d_3 : register(s3);
#if HG_PASS != 14
Texture2D<float4> MT_u2d_4 : register(t4);
SamplerState MS_u2d_4 : register(s4);
#endif
#if HG_DYNAMIC
Texture2D<float4> MT_dynamic_light_gel_texture : register(t5);
SamplerState MS_dynamic_light_gel_texture : register(s5);
Texture2D<float4> MT_shadow_depth_map_1 : register(t6);
SamplerComparisonState MS_shadow_depth_map_1 : register(s6);
#elif HG_PASS != 1
Texture2D<float4> MT_u2d_5 : register(t5);
SamplerState MS_u2d_5 : register(s5);
Texture2D<float4> MT_u2d_6 : register(t6);
SamplerState MS_u2d_6 : register(s6);
Texture2D<float4> MT_u2d_7 : register(t7);
SamplerState MS_u2d_7 : register(s7);
#if HG_STATIC
Texture2D<float4> MT_u2d_8 : register(t8);
SamplerState MS_u2d_8 : register(s8);
Texture2D<float4> MT_u2d_9 : register(t9);
SamplerState MS_u2d_9 : register(s9);
Texture2D<float4> MT_u2d_10 : register(t10);
SamplerState MS_u2d_10 : register(s10);
#endif
#endif

cbuffer MaterialParameters : register(b10)
{
    uint4 MP_uber_opts;
    float4 MP_albedo_color;
    float4 MP_base_map_xform;
    float4 MP_detail_map_xform;
    float4 MP_detail_map2_xform;
    float4 MP_detail_map_overlay_xform;
    float4 MP_debug_tint;
#if HG_PASS != 14
    float4 MP_warp_map_xform;
    float4 MP_warp_amount_x;
    float4 MP_warp_amount_y;
#endif
#if HG_STATIC || HG_PASS == 14
    float4 MP_self_illum_intensity;
    float4 MP_self_illum_map_xform;
    float4 MP_self_illum_color;
    float4 MP_channel_a;
    float4 MP_channel_b;
    float4 MP_channel_c;
    float4 MP_alpha_mask_map_xform;
    float4 MP_noise_map_a_xform;
    float4 MP_noise_map_b_xform;
    float4 MP_color_medium;
    float4 MP_color_sharp;
    float4 MP_color_wide;
    float4 MP_thinness_medium;
    float4 MP_thinness_sharp;
    float4 MP_thinness_wide;
    float4 MP_self_illum_detail_map_xform;
    float4 MP_primary_change_color;
    float4 MP_primary_change_color_blend;
    float4 MP_layer_depth;
    float4 MP_layer_contrast;
    float4 MP_texcoord_aspect_ratio;
    float4 MP_depth_darken;
    float4 MP_layers_of_4;
    float4 MP_self_illum_heat_color;
#endif
#if HG_STATIC
    float4 MP_overlay_map_xform;
    float4 MP_overlay_tint;
    float4 MP_overlay_intensity;
    float4 MP_overlay_detail_map_xform;
    float4 MP_overlay_multiply_map_xform;
    float4 MP_edge_fade_center_tint;
    float4 MP_edge_fade_edge_tint;
    float4 MP_edge_fade_power;
#endif
};

#include "../halogram/globals.hlsli"
#include "../halogram/interpolators.hlsli"

// opt_words[0]:
//   [0..3]  albedo (0, 2, 6)
//   [4..7]  self_illumination (0..9)
//   [8..10] blend_mode (0..4)
//   [11..12] misc (0..3)
//   [13..14] warp (0..2)
// opt_words[1]:
//   [0..2]  overlay (0..4)
//   [3]     edge_fade (0..1)
//   [4]     forward (blend != 0 || misc == 1 || misc == 2)
//   [5]     local_surface
//   [6]     do_warp
//   [7]     do_debug_tint

static const float hgDetailGain = 4.59479f;

float2 hgCoordsUber(float2 uv, float4 mapping, bool rotating)
{
    if (rotating)
    {
        float s = sin(mapping.x), c = cos(mapping.x);
        float2 p = uv - mapping.zw;
        float2 coord;
        coord.x = mapping.y * (c * p.x - s * p.y);
        coord.y = mapping.y * (s * p.x + c * p.y);
        return coord + mapping.zw;
    }
    return uv * mapping.xy + mapping.zw;
}

float2 hgWarpUber(float2 uv, bool doWarp, bool rotating)
{
#if HG_PASS != 14
    if (doWarp)
    {
        float2 c = hgCoordsUber(uv, MP_warp_map_xform, rotating);
        return uv + MT_u2d_4.Sample(MS_u2d_4, c).rg * float2(MP_warp_amount_x.x, MP_warp_amount_y.x);
    }
#endif
    return uv;
}

float4 hgAlbedoUber(float2 uv, float3 normal, uint albedo, bool rotating, bool doDebugTint)
{
    float4 diffuse;
    if (albedo == 2)
    {
        diffuse = MP_albedo_color;
    }
    else
    {
        float4 base = MT_u2d_0.SampleBias(MS_u2d_0, hgCoordsUber(uv, MP_base_map_xform, rotating), ps_global_mip_bias);
        float4 grain = MT_u2d_1.SampleBias(MS_u2d_1, hgCoordsUber(uv, MP_detail_map_xform, rotating), ps_global_mip_bias);
        if (albedo == 6)
        {
            float4 second = MT_u2d_2.SampleBias(MS_u2d_2, hgCoordsUber(uv, MP_detail_map2_xform, rotating), ps_global_mip_bias);
            float4 overlay = MT_u2d_3.SampleBias(MS_u2d_3, hgCoordsUber(uv, MP_detail_map_overlay_xform, rotating), ps_global_mip_bias);
            float4 mix = (1 - base.a) * grain + base.a * second;
            diffuse = float4(base.rgb * (hgDetailGain * hgDetailGain) * mix.rgb * overlay.rgb,
                             mix.a * overlay.a);
        }
        else
        {
            diffuse = float4(base.rgb * (grain.rgb * hgDetailGain) * MP_albedo_color.rgb,
                             base.a * grain.a * MP_albedo_color.a);
        }
    }
    if (doDebugTint)
    {
        diffuse.rgb = lerp(diffuse.rgb, MP_debug_tint.rgb, MP_debug_tint.a);
        if (p_shader_pc_albedo_lighting != 0)
        {
            const float3 key = float3(0.68, 0.48, -0.6);
            const float3 fill = float3(-0.3, -0.7, -0.6);
            float weight = saturate(dot(normal, key)) * 1.2;
            weight += saturate(dot(normal, -key)) * 0.5;
            weight += saturate(dot(normal, fill)) * 0.7;
            weight += saturate(dot(normal, -fill)) * 0.4;
            diffuse.rgb *= weight;
        }
    }
    return diffuse;
}

#if HG_PASS == 1
HgTargets albedo_ps(HgPixel input)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint albedo = w0 & 0xf;
    uint blendMode = (w0 >> 8) & 0x7;
    bool rotating = ((w0 >> 11) & 0x3) == 3;
    bool doWarp = ((w1 >> 6) & 1) != 0;
    bool doDebugTint = ((w1 >> 7) & 1) != 0;

    float2 uv = hgWarpUber(input.uv, doWarp, rotating);
    float4 paint = hgAlbedoUber(uv, input.normal.xyz, albedo, rotating, doDebugTint);
    if (blendMode == 0)
        paint.a = 1;
    HgTargets gbuffer;
    gbuffer.color = paint;
    gbuffer.auxiliary = float4(input.normal.xyz * 0.5 + 0.5, paint.a);
    return gbuffer;
}

#else
float hgAlphaUber(float4 paint, uint blendMode)
{
    if (blendMode == 1) return 0;
    if (blendMode == 3) return paint.a;
    return 1;
}

#if HG_PASS != 14
void hgSurfaceUber(float2 uv, float2 pixel, float3 vertexNormal,
                   uint albedo, bool rotating, bool forward, bool localSurface, bool doDebugTint,
                   out float4 diffuse, out float3 normal)
{
    if (forward && actually_calc_albedo)
    {
        normal = vertexNormal;
        if (localSurface)
            diffuse = hgAlbedoUber(uv, normal, albedo, rotating, doDebugTint);
        else
            diffuse = 0;
    }
    else
    {
        int3 at = int3(pixel, 0);
        normal = normal_texture.Load(at).xyz * 2 - 1;
        diffuse = albedo_texture.Load(at);
    }
}
#endif

#if HG_STATIC || HG_PASS == 14
float3 hgEmissionUber(float2 uv, inout float3 diffuse, float3 tangentEye, uint si, bool rotating)
{
    if (si == 7)
    {
        float3 light = MT_u2d_5.Sample(MS_u2d_5, hgCoordsUber(uv, MP_self_illum_map_xform, rotating)).rgb;
        float ramp = light.g * 10.0f - 9.0f;
        float lift = max(ramp, 0.0f);
        float3 baseLight = lift + (1 - lift) * diffuse;
        float3 tint = MP_primary_change_color_blend.x * MP_primary_change_color.rgb
                    + (1 - MP_primary_change_color_blend.x) * MP_self_illum_color.rgb;
        return baseLight * tint * MP_self_illum_intensity.x * light;
    }

    float3 glow = 0;
    if (si == 1)
    {
        glow = MT_u2d_5.Sample(MS_u2d_5, hgCoordsUber(uv, MP_self_illum_map_xform, rotating)).rgb * MP_self_illum_color.rgb;
    }
    else if (si == 2)
    {
        float3 weights = MT_u2d_5.Sample(MS_u2d_5, hgCoordsUber(uv, MP_self_illum_map_xform, rotating)).rgb;
        glow = (weights.r * MP_channel_a.a) * MP_channel_a.rgb
             + (weights.g * MP_channel_b.a) * MP_channel_b.rgb
             + (weights.b * MP_channel_c.a) * MP_channel_c.rgb;
    }
    else if (si == 3)
    {
        float mask = MT_u2d_5.Sample(MS_u2d_5, hgCoordsUber(uv, MP_alpha_mask_map_xform, rotating)).a;
        float noiseA = MT_u2d_6.Sample(MS_u2d_6, hgCoordsUber(uv, MP_noise_map_a_xform, rotating)).r;
        float noiseB = MT_u2d_7.Sample(MS_u2d_7, hgCoordsUber(uv, MP_noise_map_b_xform, rotating)).r;
        float field = max(1 - abs(noiseA - noiseB), 1e-6f);
        float middle = pow(field, MP_thinness_medium.x);
        float core = pow(field, MP_thinness_sharp.x);
        float rim = pow(field, MP_thinness_wide.x);
        float outerBand = rim - middle;
        float innerBand = middle - core;
        glow = (MP_color_medium.rgb * MP_color_medium.a * innerBand
              + MP_color_sharp.rgb * MP_color_sharp.a * core
              + MP_color_wide.rgb * MP_color_wide.a * outerBand) * mask;
    }
    else if (si == 4)
    {
        glow = diffuse * MP_self_illum_color.rgb;
        diffuse = 0;
    }
    else if (si == 5)
    {
        float3 light = MT_u2d_5.Sample(MS_u2d_5, hgCoordsUber(uv, MP_self_illum_map_xform, rotating)).rgb;
        float3 grain = MT_u2d_6.Sample(MS_u2d_6, hgCoordsUber(uv, MP_self_illum_detail_map_xform, rotating)).rgb;
        glow = light * (grain * hgDetailGain) * MP_self_illum_color.rgb;
    }
    else if (si == 8)
    {
        float2 cursor = hgCoordsUber(uv, MP_self_illum_map_xform, rotating);
        float3 integral = 0;
        float transmission = 1;
#if HG_PASS == 14
        float2 travel = tangentEye.xy;
#else
        float2 travel = tangentEye.xy * MP_self_illum_map_xform.xy
                      * float2(MP_texcoord_aspect_ratio.x, 1) * MP_layer_depth.x;
#endif
        float layers = MP_layers_of_4.x;
        float2 stride = travel / (layers * 4);
        for (int group = 0; group < layers; ++group)
        {
            integral += transmission * MT_u2d_5.Sample(MS_u2d_5, cursor).rgb; cursor -= stride; transmission *= MP_depth_darken.x;
            integral += transmission * MT_u2d_5.Sample(MS_u2d_5, cursor).rgb; cursor -= stride; transmission *= MP_depth_darken.x;
            integral += transmission * MT_u2d_5.Sample(MS_u2d_5, cursor).rgb; cursor -= stride; transmission *= MP_depth_darken.x;
            integral += transmission * MT_u2d_5.Sample(MS_u2d_5, cursor).rgb; cursor -= stride; transmission *= MP_depth_darken.x;
        }
        float3 mean = max(integral / max(layers * 4, 1.0f), 1e-6f);
        glow = pow(mean, MP_layer_contrast.x) * MP_self_illum_color.rgb;
    }
    else if (si == 9)
    {
        float2 center = hgCoordsUber(uv, MP_self_illum_map_xform, rotating);
        uint2 size;
        MT_u2d_5.GetDimensions(size.x, size.y);
        float2 halfStep = 0.5 / float2(size);
        float2 a = MT_u2d_5.Sample(MS_u2d_5, center + halfStep).rg;
        float2 b = MT_u2d_5.Sample(MS_u2d_5, float2(center.x - halfStep.x, center.y + halfStep.y)).rg;
        float2 c = MT_u2d_5.Sample(MS_u2d_5, center - halfStep).rg;
        float2 d = MT_u2d_5.Sample(MS_u2d_5, float2(center.x + halfStep.x, center.y - halfStep.y)).rg;
        float2 heat = (a + b + c + d) * 0.25;
        glow = heat.r * MP_self_illum_color.rgb + (1 - heat.r) * heat.g * MP_self_illum_heat_color.rgb;
    }
    return glow * MP_self_illum_intensity.x;
}
#endif

#if HG_STATIC
float3 hgOverlayUber(float3 emission, float2 uv, uint overlay, bool rotating)
{
    if (overlay == 4)
        emission *= MT_u2d_10.Sample(MS_u2d_10, hgCoordsUber(uv, MP_overlay_multiply_map_xform, rotating)).rgb;
    if (overlay == 1)
    {
        emission += (MP_overlay_tint.rgb * MP_overlay_intensity.x)
                  * MT_u2d_8.Sample(MS_u2d_8, hgCoordsUber(uv, MP_overlay_map_xform, rotating)).rgb;
    }
    else if (overlay == 2 || overlay == 4)
    {
        float3 pattern = MT_u2d_8.Sample(MS_u2d_8, hgCoordsUber(uv, MP_overlay_map_xform, rotating)).rgb
                       * MT_u2d_9.Sample(MS_u2d_9, hgCoordsUber(uv, MP_overlay_detail_map_xform, rotating)).rgb;
        emission += pattern * hgDetailGain * MP_overlay_tint.rgb * MP_overlay_intensity.x;
    }
    else if (overlay == 3)
    {
        emission *= MT_u2d_8.Sample(MS_u2d_8, hgCoordsUber(uv, MP_overlay_map_xform, rotating)).rgb
                  * MP_overlay_tint.rgb * MP_overlay_intensity.x;
    }
    return emission;
}

float3 hgEdgeFadeUber(float3 color, float cosine, bool edgeFade)
{
    if (edgeFade)
    {
        float a = abs(cosine);
        float center = a > 0 ? pow(a, MP_edge_fade_power.x) : (MP_edge_fade_power.x <= 0 ? 1 : 0);
        color *= lerp(MP_edge_fade_edge_tint.rgb, MP_edge_fade_center_tint.rgb, center);
    }
    return color;
}

#if HG_PASS == 3
#define HG_ENTRY static_per_pixel_ps
#elif HG_PASS == 4
#define HG_ENTRY static_per_vertex_ps
#elif HG_PASS == 5
#define HG_ENTRY static_sh_ps
#else
#define HG_ENTRY static_prt_ps
#endif

HgTargets HG_ENTRY(HgPixel input)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint albedo = w0 & 0xf;
    uint si = (w0 >> 4) & 0xf;
    uint blendMode = (w0 >> 8) & 0x7;
    bool rotating = ((w0 >> 11) & 0x3) == 3;
    uint overlay = w1 & 0x7;
    bool edgeFade = ((w1 >> 3) & 1) != 0;
    bool forward = ((w1 >> 4) & 1) != 0;
    bool localSurface = ((w1 >> 5) & 1) != 0;
    bool doWarp = ((w1 >> 6) & 1) != 0;
    bool doDebugTint = ((w1 >> 7) & 1) != 0;

#if HG_PASS == 4
    float3 scatter = float3(input.uv.zw, input.transmission.w);
#else
    float3 scatter = input.scatter;
#endif
    float3x3 basis = float3x3(input.tangent, input.bitangent, input.normal.xyz);
    float3 eye = normalize(input.toEye);
    float3 tangentEye = mul(basis, eye);
    float2 uv = hgWarpUber(input.uv.xy, doWarp, rotating);
    float4 paint;
    float3 normal;
    hgSurfaceUber(uv, input.position.xy, basis[2], albedo, rotating, forward, localSurface, doDebugTint, paint, normal);
    float incidence = 0;
    if (edgeFade)
    {
        float3 unitNormal = normal / sqrt(max(dot(normal, normal), 1e-12f));
        incidence = dot(eye, unitNormal);
    }
    float3 light = hgEmissionUber(uv, paint.rgb, tangentEye, si, rotating) * g_alt_exposure.x;
    light = hgEdgeFadeUber(hgOverlayUber(light, uv, overlay, rotating), incidence, edgeFade);
    light *= input.transmission.rgb;
    if (blendMode != 1)
        light += scatter;
    return hgExpose(float4(light * g_exposure.x, hgAlphaUber(paint, blendMode)));
}

#elif HG_PASS == 14
#include "../halogram/lighting.hlsli"

HgTargets static_per_vertex_color_ps(HgPixel input)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint albedo = w0 & 0xf;
    uint si = (w0 >> 4) & 0xf;
    uint blendMode = (w0 >> 8) & 0x7;
    bool rotating = ((w0 >> 11) & 0x3) == 3;
    bool forward = ((w1 >> 4) & 1) != 0;
    bool doDebugTint = ((w1 >> 7) & 1) != 0;

    input.normal = normalize(input.normal.xyz);
    float4 paint;
    if (forward && actually_calc_albedo)
        paint = hgAlbedoUber(input.uv.xy, input.normal, albedo, rotating, doDebugTint);
    else
        paint = albedo_texture.Load(int3(input.position.xy, 0));
    float3 glow = hgEmissionUber(input.uv.xy, paint.rgb, 0, si, rotating) * g_alt_exposure.x;
    float3 specular;
    float3 lights = hgLocalLights(input.toEye, input.normal, specular);
    float3 light = ((input.irradiance + lights) * paint.rgb + glow) * input.transmission.rgb;
    if (blendMode != 1)
        light += input.scatter;
    return hgExpose(float4(light * g_exposure.x, hgAlphaUber(paint, blendMode)));
}

#else
// Dynamic light (ep 9, 17)
float3 hgLight(int index, float3 position, out float3 direction)
{
    float3 ray = HG_LIGHT(index, 0).xyz - position;
    float distance2 = dot(ray, ray);
    direction = ray * rsqrt(distance2);
    float2 response = float2(1.0f / (HG_LIGHT(index, 0).w + distance2), dot(direction, HG_LIGHT(index, 1).xyz));
    response = max(0.0001f, response * HG_LIGHT(index, 3).xy + HG_LIGHT(index, 3).zw);
    float cone = pow(response.y, HG_LIGHT(index, 2).w) + HG_LIGHT(index, 1).w;
    float attenuation = saturate(response.x) * saturate(cone);
    return HG_LIGHT(index, 2).rgb * attenuation;
}

float hgDepthTapUber(float3 projected, float dx, float dy)
{
    return MT_shadow_depth_map_1.SampleCmp(MS_shadow_depth_map_1,
               projected.xy + float2(dx, dy) / 512, projected.z);
}

float hgShadowUber(float3 projected)
{
    float sum = 0;
#if HG_PASS == 9
    [unroll] for (int y = 0; y < 2; ++y)
        [unroll] for (int x = 0; x < 2; ++x)
            sum += hgDepthTapUber(projected, x - 0.5, y - 0.5);
    return sum * 0.25;
#else
    [unroll] for (int y = 0; y < 4; ++y)
        [unroll] for (int x = 0; x < 4; ++x)
            if ((x == 1 || x == 2) || (y == 1 || y == 2))
                sum += hgDepthTapUber(projected, x - 1.5, y - 1.5);
    return sum / 12;
#endif
}

#if HG_PASS == 9
#define HG_ENTRY dynamic_light_ps
#else
#define HG_ENTRY dynamic_light_cine_ps
#endif

HgTargets HG_ENTRY(HgPixel input)
{
    uint w0 = MP_uber_opts.x;
    uint w1 = MP_uber_opts.y;
    uint albedo = w0 & 0xf;
    uint blendMode = (w0 >> 8) & 0x7;
    bool rotating = ((w0 >> 11) & 0x3) == 3;
    bool forward = ((w1 >> 4) & 1) != 0;
    bool localSurface = ((w1 >> 5) & 1) != 0;
    bool doWarp = ((w1 >> 6) & 1) != 0;
    bool doDebugTint = ((w1 >> 7) & 1) != 0;

    float2 lightUV = hgWarpUber(input.uv.xy, doWarp, rotating);
    float3 direction;
    float3 incident = hgLight(0, Camera_Position_PS - input.toEye, direction);
    float3 projection = input.projection.xyz / input.projection.w;
    incident *= MT_dynamic_light_gel_texture.Sample(MS_dynamic_light_gel_texture, hgCoordsUber(projection.xy, hgGelTransform, rotating)).rgb;
    float4 paint;
    float3 normal;
    hgSurfaceUber(lightUV, input.position.xy, input.normal, albedo, rotating, forward, localSurface, doDebugTint, paint, normal);
    cr_half3 lightDir = direction, surfaceNormal = normal, surfaceAlbedo = paint.rgb;
    cr_half diffuse = dot(lightDir, surfaceNormal);
    float3 radiance = incident * (diffuse * surfaceAlbedo);
    float visibility = 1;
    if (dynamic_light_shadowing)
        if (dot(radiance, radiance) > 0)
            visibility = hgShadowUber(projection);
    return hgExpose(float4(radiance * g_exposure.x * visibility, hgAlphaUber(paint, blendMode)));
}
#endif
#endif
