#if defined(VERTEX_SHADER) && defined(pc)
#include "foliage_vertex.hlsli"
#endif
#ifdef PIXEL_SHADER
#include "tpl_abi.hlsli"

#if TPL_PASS == TPL_PASS_albedo
PARAM(float4, albedo_color);
SAMPLER(2D, base_map);
PARAM(float4, base_map_xform);
SAMPLER(2D, detail_map);
PARAM(float4, detail_map_xform);
#if defined(pc) && !defined(SC_PORT_RETAIL)
PARAM(float4, debug_tint);
#endif
#endif
SAMPLER(2D, alpha_test_map);
PARAM(float4, alpha_test_map_xform);

float leaf_coverage(float2 uv)
{
    float a = TPL_SAMPLE(alpha_test_map, material_uv(uv, alpha_test_map_xform)).a;
#ifdef pc
#ifdef SC_PORT_RETAIL
#else
    clip(a - 0.5f);
#endif
#endif
    return a;
}

#if TPL_PASS == TPL_PASS_albedo
struct LeafSurface
{
    float4 position : TPL_POSITION;
    TPL_CLIP
    float2 uv : TEXCOORD0;
    float4 normal : TEXCOORD1;
};

TargetPair albedo_ps(LeafSurface input)
{
    float a = leaf_coverage(input.uv);
    float3 base = TPL_BIASED(base_map, material_uv(input.uv, base_map_xform)).rgb;
    float3 detail = TPL_BIASED(detail_map, material_uv(input.uv, detail_map_xform)).rgb;
    float3 color = base * (detail * 4.59479) * albedo_color.rgb;
#if defined(pc) && !defined(SC_PORT_RETAIL)
    color = lerp(color, debug_tint.rgb, debug_tint.a);
    if (p_shader_pc_albedo_lighting != 0)
    {
        float3 axis_a = float3(0.68, 0.48, -0.6);
        float3 axis_b = float3(-0.3, -0.7, -0.6);
        float light = 1.2 * saturate(dot(input.normal.xyz, axis_a));
        light += 0.5 * saturate(dot(input.normal.xyz, -axis_a));
        light += 0.7 * saturate(dot(input.normal.xyz, axis_b));
        light += 0.4 * saturate(dot(input.normal.xyz, -axis_b));
        color *= light;
    }
#endif
    return surface_buffers(float4(color, a), input.normal.xyz);
}
#else
#ifdef pc
Texture2D<float4> albedo_texture : register(t16);
#else
sampler2D albedo_texture : register(s10);
float4 p_tiling_vpos_offset : register(c108);
#endif

struct LeafLighting
{
    float4 position : TPL_POSITION;
    TPL_CLIP
    float2 uv : TEXCOORD0;
    float3 irradiance : TEXCOORD1;
    float3 transmission : COLOR0;
    float3 scatter : COLOR1;
};

TargetPair leaf_lighting(LeafLighting input)
{
    float coverage = leaf_coverage(input.uv);
#ifdef pc
    float4 surface = albedo_texture.Load(int3(input.position.xy, 0));
#else
    float2 pixel = input.position.xy + p_tiling_vpos_offset.xy;
    float4 surface;
    asm {
        tfetch2D surface, pixel, albedo_texture, UnnormalizedTextureCoords=true,
            MinFilter=point, MagFilter=point, MipFilter=point, AnisoFilter=disabled
    };
#endif
    float3 light = input.irradiance * surface.rgb * input.transmission + input.scatter;
    return accumulation(float4(max(light * g_exposure.x, 0), coverage));
}

TargetPair static_per_pixel_ps(LeafLighting input) { return leaf_lighting(input); }
TargetPair static_per_vertex_ps(LeafLighting input) { return leaf_lighting(input); }
TargetPair static_sh_ps(LeafLighting input) { return leaf_lighting(input); }
TargetPair static_prt_ps(LeafLighting input) { return leaf_lighting(input); }
#endif
#endif
