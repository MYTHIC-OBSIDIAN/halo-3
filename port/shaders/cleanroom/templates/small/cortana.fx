#if defined(VERTEX_SHADER) && defined(pc)
#include "../shader/passes.hlsli"
#if CR_PASS == 1 || CR_PASS == 5
#include "../shader/vertex.hlsli"
#elif CR_PASS == 6 || CR_PASS == 12
#include "cortana_vertex.hlsli"
#endif
#endif
#ifdef PIXEL_SHADER
#define TPL_CORTANA
#include "tpl_abi.hlsli"

PARAM(float4, albedo_color);
SAMPLER(2D, base_map);
PARAM(float4, base_map_xform);
#if TPL_PASS != TPL_PASS_albedo
SAMPLER(2D, detail_map);
PARAM(float4, detail_map_xform);
#include "normal_map.hlsli"
#include "cortana_lighting.hlsli"
#endif
#if category_alpha_test
SAMPLER(2D, alpha_test_map);
PARAM(float4, alpha_test_map_xform);
#endif

#if category_alpha_test
void test_hologram_coverage(float2 uv)
{
    float coverage = TPL_SAMPLE(alpha_test_map, material_uv(uv, alpha_test_map_xform)).a;
    clip(coverage - 0.5);
}
#endif

float4 hologram_base(float2 uv)
{
#if category_alpha_test
    test_hologram_coverage(uv);
#endif
    return TPL_BIASED(base_map, material_uv(uv, base_map_xform)) * albedo_color;
}

#if TPL_PASS == TPL_PASS_albedo

struct HologramSurface
{
    float4 position : TPL_POSITION;
    TPL_CLIP
    float2 uv : TEXCOORD0;
    float4 normal : TEXCOORD1;
    float3 bitangent : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 to_eye : TEXCOORD4;
};

TargetPair albedo_ps(HologramSurface input)
{
    return surface_buffers(hologram_base(input.uv), input.normal.xyz);
}

#else

#ifdef pc
PARAM(float, layer_count);
#define DETAIL_STEPS layer_count
#else
// The tag binds the normalization divisor and the hardware loop count in
// different constant files. FXC cannot bind both files to a single float.
int detail_steps : register(i1);
#if category_alpha_test
float layer_count : register(c242);
#else
float layer_count : register(c241);
#endif
#define DETAIL_STEPS detail_steps
#endif
PARAM(float, layer_depth);
PARAM(float, layer_contrast);
PARAM(float, texcoord_aspect_ratio);
PARAM(float, depth_darken);
PARAM(float4, detail_color);
SAMPLER(2D, scanline_map);
PARAM(float4, scanline_map_xform);
PARAM(float, scanline_amount_opaque);
PARAM(float, scanline_amount_transparent);

float4 layered_emission(float2 uv, float2 eye_xy)
{
    float2 center = material_uv(uv, detail_map_xform);
    float2 step_uv = eye_xy * detail_map_xform.xy * float2(texcoord_aspect_ratio, 1);
    step_uv *= layer_depth;
    step_uv /= layer_count;
    float transmittance = 1;
    float4 sum = 0;
    [loop] for (int i = 0; i < DETAIL_STEPS; ++i)
    {
        sum += transmittance * TPL_BIASED(detail_map, center);
        center -= step_uv;
        transmittance *= depth_darken;
    }
    sum /= layer_count;
    return float4(pow(sum.rgb, layer_contrast), sum.a) * detail_color;
}

float4 hologram_light(float2 uv, float2 pixel, float3x3 frame, float3 to_eye,
                      float4 transfer, float3 extinction, float3 scatter)
{
    float4 base = hologram_base(uv);
    float3 eye = normalize(to_eye);
    float3 local_eye = mul(frame, eye);
#if defined(pc) && defined(SC_PORT_RETAIL) && TPL_PASS == TPL_PASS_active_camo
    // The main target uses the authored 640-row mask grid at higher resolutions.
    float grid_scale = all(texture_size == ps_global_render_resolution)
                     ? min(1.0, 640.0 / texture_size.y) : 1.0;
    float2 grid = max((floor(pixel) + 0.5) * grid_scale - 0.5, 0.0);
    float2 uv_origin = material_uv(floor(grid), scanline_map_xform);
    uint width, rows;
    scanline_map.t.GetDimensions(width, rows);
    uv_origin += (1.5 / 1024.0) / float2(width, rows);
    float2 dx = float2(scanline_map_xform.x, 0.0);
    float2 dy = float2(0.0, scanline_map_xform.y);
    float4 stripe = scanline_map.t.SampleGrad(scanline_map.s, uv_origin, dx, dy);
    if (grid_scale < 1.0)
    {
        float2 phase = frac(grid);
        float4 right = scanline_map.t.SampleGrad(scanline_map.s, uv_origin + dx, dx, dy);
        float4 lower = scanline_map.t.SampleGrad(scanline_map.s, uv_origin + dy, dx, dy);
        float4 diagonal = scanline_map.t.SampleGrad(scanline_map.s, uv_origin + dx + dy, dx, dy);
        stripe = lerp(lerp(stripe, right, phase.x), lerp(lower, diagonal, phase.x), phase.y);
    }
#elif defined(pc)
    pixel /= 1.5 * (ps_global_render_resolution.y / 720);
    float4 stripe = TPL_BIASED(scanline_map, material_uv(pixel, scanline_map_xform));
#else
    pixel /= 1.5;
    float4 stripe = TPL_BIASED(scanline_map, material_uv(pixel, scanline_map_xform));
#endif
    stripe = lerp(1, stripe, lerp(scanline_amount_transparent, scanline_amount_opaque, base.a));
    float4 pigment = base * stripe + (1 - base.a) * layered_emission(uv, local_eye.xy);
    float3 radiance = illuminate(pigment, uv, material_normal(uv, frame), to_eye, eye, transfer);
    return float4((radiance * extinction + scatter) * g_alt_exposure.y * 2, 1 - pigment.a);
}

#if TPL_PASS == TPL_PASS_static_sh
struct HologramSH
{
    float4 position : TPL_POSITION;
    TPL_CLIP
    float3 uv_light : TEXCOORD0;
    float3 normal : TEXCOORD3;
    float3 bitangent : TEXCOORD4;
    float3 tangent : TEXCOORD5;
    float3 to_eye : TEXCOORD6;
    float3 extinction : COLOR0;
    float4 scatter : COLOR1;
};

TargetPair static_sh_ps(HologramSH input)
{
    float3x3 frame = float3x3(normalize(input.tangent), normalize(input.bitangent), normalize(input.normal));
    float4 transfer = float4(1, 0, 1, dot(frame[2], k_ps_dominant_light_direction.xyz));
    float4 color = hologram_light(input.uv_light.xy, input.position.xy, frame, input.to_eye,
                                  transfer, input.extinction, input.scatter.rgb);
    color.rgb = max(color.rgb, 0);
    return accumulation(color);
}
#else
struct HologramPRT
{
    float4 position : TPL_POSITION;
    TPL_CLIP
    float4 uv_depth : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float3 bitangent : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 to_eye : TEXCOORD4;
    float4 transfer : TEXCOORD5;
    float3 extinction : COLOR0;
    float4 scatter : COLOR1;
    float4 distortion : TEXCOORD6;
};

#if TPL_PASS == TPL_PASS_active_camo
// Material declaration order is the packed PC constant-buffer order.
PARAM(float, warp_fade_offset);
PARAM(float, warp_amount);
SAMPLER(2D, fade_gradient_map);
PARAM(float4, fade_gradient_map_xform);
PARAM(float, fade_gradient_scale);
#ifndef pc
float2 texture_size : register(c14);
float4 k_ps_distort_bounds PARAM_REGISTER_k_ps_distort_bounds;
sampler2D scene_ldr_texture : register(s10);
#endif

TargetPair active_camo_ps(HologramPRT input)
{
    float3x3 frame = float3x3(input.tangent, input.bitangent, input.normal);
    float4 color = hologram_light(input.uv_depth.xy, input.position.xy, frame, input.to_eye,
                                  input.transfer, input.extinction, input.scatter.rgb);
    float opacity = TPL_BIASED(fade_gradient_map, material_uv(input.uv_depth.xy, fade_gradient_map_xform)).a;
    opacity = opacity * fade_gradient_scale + input.scatter.w;
    float2 warp = input.distortion.xy * warp_amount * saturate(opacity + warp_fade_offset);
#if defined(pc) && defined(SC_PORT_RETAIL)
    float2 screen = (floor(input.position.xy) + 0.5) / texture_size;
#else
    float2 screen = (input.position.xy + 0.5) / texture_size;
#endif
    screen += warp * float2(1.0 / 16, 1.0 / 9) / max(0.5, input.uv_depth.w);
    screen = clamp(screen, k_ps_distort_bounds.xy, k_ps_distort_bounds.zw);
#ifdef pc
    screen = clamp(ps_global_viewport_top_left_pixel * ps_global_render_pixel_size
                   + screen * ps_global_viewport_res_multipliers, ps_global_viewport_bounds_uv.xy,
                   ps_global_viewport_bounds_uv.zw);
#ifdef SC_PORT_RETAIL
    uint width, height;
    GlobalTexture_scene_ldr_texture.GetDimensions(width, height);
    screen += (1.5 / 1024.0) / float2(width, height);
#endif
    float3 scene = GlobalTexture_scene_ldr_texture.Sample(GlobalSampler_scene_ldr_texture, screen).rgb;
#ifndef SC_PORT_RETAIL
    scene = scene <= 0.04045 ? scene / 12.92 : pow((scene + 0.055) / 1.055, 2.4);
#endif
#else
    float3 scene = tex2D(scene_ldr_texture, screen).rgb;
#endif
    float through = saturate(color.a + saturate(1 - opacity));
    return accumulation(float4(lerp(color.rgb, scene, through), 1));
}
#else
TargetPair static_prt_ps(HologramPRT input)
{
    float3x3 frame = float3x3(normalize(input.tangent), normalize(input.bitangent), normalize(input.normal));
    float4 color = hologram_light(input.uv_depth.xy, input.position.xy, frame, input.to_eye,
                                  input.transfer, input.extinction, input.scatter.rgb);
    color.rgb = max(color.rgb, 0);
    return accumulation(color);
}
#endif
#endif
#endif
#endif
