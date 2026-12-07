#include "surface.hlsli"
#ifdef pc
#define SC_CLIP_DISTANCE float clipDistance : SV_ClipDistance;
#define SC_POSITION SV_Position
#define SC_NORMAL_TYPE float4
#define SC_TEXCOORD_TYPE float3
#else
#define SC_CLIP_DISTANCE
#ifdef PS_VPOS
#define SC_POSITION VPOS
#else
#define SC_POSITION POSITION
#endif
#define SC_NORMAL_TYPE float3
#define SC_TEXCOORD_TYPE float2
#endif

#if SC_GBUFFER
struct ScAlbedoInput
{
    float4 position : SC_POSITION;
    SC_CLIP_DISTANCE
    float2 uv : TEXCOORD0;
    SC_NORMAL_TYPE normal : TEXCOORD1;
    float3 bitangent : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 eye : TEXCOORD4;
};

CrAccumOut albedo_ps(ScAlbedoInput pixel)
{
    float3x3 frame = float3x3(pixel.tangent, pixel.bitangent, pixel.normal.xyz);
    ScSurface s = sc_make_surface(pixel.uv, frame, pixel.eye);
    CrAccumOut buffers;
    buffers.ldr = s.pigment;
#if SC_ATOC && !category_blend_mode && !defined(NO_ALPHA_TO_COVERAGE)
    buffers.ldr.a = s.coverage;
#endif
    buffers.hdr = float4(s.normal * 0.5f + 0.5f, buffers.ldr.a);
    return buffers;
}

CrAccumOut static_default_ps(ScAlbedoInput pixel)
{
    return sc_surface_targets(albedo_ps(pixel).ldr, true, true);
}
#elif SC_PASS == 12
#ifdef pc
SC_BUFFER(19) cbuffer ActiveCamoPS
{
    float4 k_ps_active_camo_factor;
    float4 k_ps_distort_bounds;
};
static float2 sc_viewport_origin = ps_global_viewport_top_left_pixel * ps_global_render_pixel_size;
static float2 sc_inverse_viewport = 1 / ps_global_viewport_res_multipliers;
Texture2D<float4> GlobalTexture_scene_ldr_texture : register(t15);
SamplerState GlobalSampler_scene_ldr_texture : register(s15);
#define SC_CLIP_DISTANCE_ARG float clipDistance : SV_ClipDistance,
#define SC_SCREEN float4 pos : SV_Position
#else
sampler2D sc_scene : register(s10);
#define SC_CLIP_DISTANCE_ARG
#define SC_SCREEN float2 pos : VPOS
#endif

CrAccumOut active_camo_ps(SC_SCREEN, SC_CLIP_DISTANCE_ARG
                          float4 projected : TEXCOORD1, float4 perturb : TEXCOORD0)
{
#ifdef pc
    float2 pixel = floor(pos.xy);
    pixel = clamp((pixel - ps_global_viewport_top_left_pixel) * sc_inverse_viewport, 0, ps_global_render_resolution);
#else
    float2 pixel = pos.xy;
#endif
    float2 uv = float2((pixel.x + 0.5f) / texture_size.x, (pixel.y + 0.5f) / texture_size.y);
    float4 distortion = k_ps_active_camo_factor;
    float2 shift = distortion.yz * perturb.xy * 0.25f * float2(1.0f / 16, 1.0f / 9);
    uv += shift / max(0.5f, projected.w);
#ifdef pc
#ifdef SC_PORT_RETAIL
    uv += (1.5f / 1024.0f) / texture_size;
#endif
    uv = clamp(sc_viewport_origin + uv * ps_global_viewport_res_multipliers, ps_global_viewport_bounds_uv.xy, ps_global_viewport_bounds_uv.zw);
    float3 background = GlobalTexture_scene_ldr_texture.Sample(GlobalSampler_scene_ldr_texture, uv).rgb;
#else
    float3 background = tex2D(sc_scene, uv).rgb;
#endif
    return sc_surface_targets(float4(background, distortion.x), false, true);
}
#elif SC_PASS == 13
struct ScDebugInput
{
    float4 position : SC_POSITION;
    SC_CLIP_DISTANCE
    float2 lightUv : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float2 uv : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 bitangent : TEXCOORD4;
    float3 eye : TEXCOORD5;
};

// The debug selector reserves three consecutive slots for lighting bands.
// The lightmap-debug pass has only geometry, so those inputs are zero.
float sc_checker_axis(float cell)
{
    float halfCell = cell * 0.5f;
    return halfCell - floor(halfCell);
}

static const float sc_uv_limit = 1.0f;
static const float sc_density_limit = 2.0f;
static const float sc_normal_limit = 3.0f;
static const float sc_mapped_limit = 4.0f;
static const float sc_tangent_limit = 5.0f;
static const float sc_bitangent_limit = 6.0f;
static const float sc_ambient_limit = 7.0f;
static const float sc_linear_limit = 8.0f;
static const float sc_quadratic_limit = 9.0f;
static const float sc_material_uv_limit = 10.0f;

float4 sc_inspect(ScDebugInput pixel, float3 mappedNormal, float3 ambient, float3 linearLight, float3 quadraticLight)
{
    float mode = p_render_debug_mode.x;
    float4 color;
    // Xenos can branch directly to the UV result after issuing a normal fetch.
#if !defined(pc) && category_bump_mapping
    if (!(mode < sc_uv_limit))
#else
    if (mode < sc_uv_limit)
        color = float4(pixel.lightUv, 0, 0);
    else
#endif
    {
        if (mode < sc_density_limit)
        {
            float2 texel = floor(pixel.lightUv * 1024.0f);
            float4 tile = float4(1, 0.7f, 0.3f, 0);
            if (sc_checker_axis(texel.x) == 0)
            {
                if (sc_checker_axis(texel.y) == 0) color = tile;
                else color = 0;
            }
            else
            {
                if (sc_checker_axis(texel.y) == 0) color = 0;
                else color = tile;
            }
        }
        else if (mode < sc_normal_limit)
            color = float4(pixel.normal, 0);
        else if (mode < sc_mapped_limit)
            color = float4(mappedNormal, 0);
        else if (mode < sc_tangent_limit)
            color = float4(pixel.tangent, 0);
        else if (mode < sc_bitangent_limit)
            color = float4(pixel.bitangent, 0);
        else if (mode < sc_ambient_limit)
            color = float4(ambient, 0);
        else if (mode < sc_linear_limit)
            color = float4(linearLight, 0);
        else if (mode < sc_quadratic_limit)
            color = float4(quadraticLight, 0);
        else if (mode < sc_material_uv_limit)
            color = float4(pixel.uv, 0, 0);
        else
            color = 0;
    }
#if !defined(pc) && category_bump_mapping
    else
        color = float4(pixel.lightUv, 0, 0);
#endif
    return color;
}

CrAccumOut lightmap_debug_mode_ps(ScDebugInput pixel)
{
    float3x3 frame = float3x3(pixel.tangent, pixel.bitangent, pixel.normal);
    float3 mapped = sc_world_normal(pixel.uv, frame);
    return sc_surface_targets(sc_inspect(pixel, mapped, 0, 0, 0), true, false);
}
#elif SC_VERTEX_COLOR
#include "vertex_color.hlsli"
#elif SC_PASS == 10
#ifdef pc
void shadow_generate_ps(float4 pos : SV_Position, float2 uv : TEXCOORD1)
{
    clip(sc_coverage(uv) - 0.5f);
}
#else
float4 shadow_generate_ps(float2 pos : VPOS, float2 uv : TEXCOORD1) : SV_Target0
{
    float alpha = sc_coverage(uv);
#if !SC_ATOC || category_blend_mode || defined(NO_ALPHA_TO_COVERAGE)
    alpha = 1;
#endif
    return float4(1, 1, 1, alpha);
}
#endif
#endif
