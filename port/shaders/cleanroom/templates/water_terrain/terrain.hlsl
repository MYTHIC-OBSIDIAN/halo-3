// WT_VARIANT is a leading 1 followed by the six material tuple digits.
// Select the render pass with entry_point, e.g. static_per_pixel.
#ifndef WT_VARIANT
#ifdef category_blending
#define WT_VARIANT (1000000 + category_blending*100000 + category_environment_map*10000 + \
    category_material_0*1000 + category_material_1*100 + category_material_2*10 + category_material_3)
#else
#define WT_VARIANT 1000000
#endif
#endif
#ifndef entry_point
#define entry_point albedo
#endif
#include "pass.hlsli"

#define WT_MORPH WT_DIGIT(100000)
#define WT_ENV   WT_DIGIT(10000)
#define WT_M0    WT_DIGIT(1000)
#define WT_M1    WT_DIGIT(100)
#define WT_M2    WT_DIGIT(10)
#define WT_LAST  WT_DIGIT(1)
// The fourth material numbers off, diffuse, glossy in that order.
#if WT_LAST == 0
#define WT_M3 2
#else
#define WT_M3 (WT_LAST - 1)
#endif
#define WT_COUNT ((WT_M0 != 2) + (WT_M1 != 2) + (WT_M2 != 2) + (WT_M3 != 2))
#define WT_GLOSSY ((WT_M0 == 1) || (WT_M1 == 1) || (WT_M2 == 1) || (WT_M3 == 1))
#define WT_PRT (WT_PASS >= 6 && WT_PASS <= 8)
#define WT_DYNAMIC (WT_PASS == 9 || WT_PASS == 17)

#if WT_PASS != 1 && WT_PASS != 3 && WT_PASS != 4 && WT_PASS != 5 && !WT_PRT && WT_PASS != 9 && WT_PASS != 13 && WT_PASS != 17
#error Unsupported terrain pass
#endif

#ifdef VERTEX_SHADER
#if WT_PRT
#include "../shader/vertex.hlsli"
#else
#include "terrain_vertex.hlsli"
#endif
#else
#include "frame.hlsli"
#include "material_bindings.hlsli"

#if WT_PASS == 13
struct DebugFragment
{
    WT_POSITION
#ifdef pc
    float clip_plane : SV_ClipDistance;
#endif
    float2 light_uv : TEXCOORD0;
    float3 n : TEXCOORD1;
    float2 uv : TEXCOORD2;
    float3 t : TEXCOORD3;
    float3 b : TEXCOORD4;
    float3 to_eye : TEXCOORD5;
};

static const float debug_grid = 1;
static const float debug_vertex_normal = 2;
static const float debug_bump_normal = 3;
static const float debug_tangent = 4;
static const float debug_bitangent = 5;
static const float debug_ambient = 6;
static const float debug_linear = 7;
static const float debug_quadratic = 8;
static const float debug_material_uv = 9;
static const float debug_end = 10;

float tile_fraction(float cell)
{
    return cell - floor(cell);
}

float4 debug_value(DebugFragment f)
{
    float4 rgb;
    if (p_render_debug_mode.x < debug_grid)
        rgb = float4(f.light_uv, 0, 0);
    else if (p_render_debug_mode.x < debug_vertex_normal)
    {
        float2 tiles = floor(f.light_uv * 1024);

        float4 amber = float4(1,.7,.3,0);
        if (tile_fraction(tiles.x * .5) == 0)
        {
            if (tile_fraction(tiles.y * .5) == 0) rgb = amber;
            else rgb = 0;
        }
        else
        {
            if (tile_fraction(tiles.y * .5) == 0) rgb = 0;
            else rgb = amber;
        }
    }
    else if (p_render_debug_mode.x < debug_bump_normal) rgb = float4(f.n,0);
    else if (p_render_debug_mode.x < debug_tangent) rgb = 0;
    else if (p_render_debug_mode.x < debug_bitangent) rgb = float4(f.t,0);
    else if (p_render_debug_mode.x < debug_ambient) rgb = float4(f.b,0);
    else if (p_render_debug_mode.x < debug_linear) rgb = 0;
    else if (p_render_debug_mode.x < debug_quadratic) rgb = 0;
    else if (p_render_debug_mode.x < debug_material_uv) rgb = 0;
    else if (p_render_debug_mode.x < debug_end) rgb = float4(f.uv, 0, 0);
    else rgb = 0;
    return rgb;
}

ColorPair lightmap_debug_mode_ps(DebugFragment f)
{
    return store_radiance(debug_value(f));
}
#else
#include "terrain_layers.hlsli"
#if WT_PASS == 1
struct AlbedoFragment
{
    WT_POSITION
#ifdef pc
    float clip_plane : SV_ClipDistance;
#endif
    float4 uv : TEXCOORD0;
    float4 n : TEXCOORD1;
    float3 b : TEXCOORD2;
    float3 t : TEXCOORD3;
};

ColorPair albedo_ps(AlbedoFragment f)
{
    float4 w = layer_weights(f.uv.xy);
    float4 albedo = 0;
    float3 bump = 0;
#if WT_M0 != 2
    accumulate_0(f.uv.xy, w.x, albedo, bump);
#endif
#if WT_M1 != 2
    accumulate_1(f.uv.xy, w.y, albedo, bump);
#endif
#if WT_M2 != 2
    accumulate_2(f.uv.xy, w.z, albedo, bump);
#endif
#if WT_M3 != 2
    accumulate_3(f.uv.xy, w.w, albedo, bump);
#endif
    albedo.rgb *= MP_global_albedo_tint.x * 4.59479;
#if defined(pc) && !defined(SC_PORT_RETAIL)
    float3x3 basis = float3x3(normalize(f.t), normalize(f.b), normalize(f.n.xyz));
#else
    float3x3 basis = float3x3(f.t, f.b, f.n.xyz);
#endif
    float3 world = mul(normalize(bump), basis);
#if defined(pc) && !defined(SC_PORT_RETAIL)
    albedo.rgb = lerp(albedo.rgb, MP_debug_tint.rgb, MP_debug_tint.a);
    if (p_shader_pc_albedo_lighting != 0)
    {
        float2 l = float2(dot(world,float3(.68,.48,-.6)), dot(world,float3(-.3,-.7,-.6)));
        albedo.rgb *= saturate(l.x)*1.2 + saturate(-l.x)*.5 + saturate(l.y)*.7 + saturate(-l.y)*.4;
    }
#endif
    ColorPair rt;
    rt.primary = albedo;
    rt.secondary = float4(world * .5 + .5, albedo.a);
    return rt;
}
#else
#include "incident_light.hlsli"
#include "terrain_lighting.hlsli"
#endif
#endif
#endif
