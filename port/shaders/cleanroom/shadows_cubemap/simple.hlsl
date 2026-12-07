//@generate world
//@generate rigid
//@generate skinned
//@entry albedo
//@entry static_default
//@entry static_per_pixel
//@entry static_sh
#include "mesh_transform.hlsli"

struct SurfaceRaster
{
    float4 position : SV_Position;
#ifdef pc
    float clip_distance : SV_ClipDistance;
#endif
    float2 uv : TEXCOORD0;
};

struct ProbeRaster
{
    float4 position : SV_Position;
#ifdef pc
    float clip_distance : SV_ClipDistance;
#endif
    float3 normal : TEXCOORD0;
    float2 uv : TEXCOORD1;
    float3 tangent : TEXCOORD3;
    float3 bitangent : TEXCOORD4;
};

#ifdef VERTEX_SHADER
// The pack passes the vertex format as an HLSL type token.
#define s_world_vertex 0
#define s_rigid_vertex 1
#define s_skinned_vertex 2

struct SurfaceVertex
{
    float3 coord : POSITION;
    float2 uv : TEXCOORD0;
    float3 normal : NORMAL;
    float3 tangent : TANGENT;
    float3 bitangent : BINORMAL;
#if vertex_type == 2
#ifdef pc
    uint4 bones : BLENDINDICES;
#else
    float4 bones : BLENDINDICES;
#endif
    float4 weights : BLENDWEIGHT;
#endif
};

float3 transform_direction(float3 v, float4 rows[3])
{
    return float3(dot(v, rows[0].xyz), dot(v, rows[1].xyz), dot(v, rows[2].xyz));
}

#if vertex_type == 2
float4 blended_row(SurfaceVertex v, float4 weights, int row)
{
    return Nodes[v.bones.x][row] * weights.x + Nodes[v.bones.y][row] * weights.y
         + Nodes[v.bones.z][row] * weights.z + Nodes[v.bones.w][row] * weights.w;
}
#endif

void unpack_mesh(inout SurfaceVertex v)
{
#if vertex_type != 0
#if vertex_type == 2
#ifdef pc
    float total = v.weights.x + v.weights.y + v.weights.z + v.weights.w;
#else
    float total = dot(v.weights, 1);
#endif
    float4 weights = v.weights / total;
#endif
    v.coord = unpack_position(v.coord);
    v.uv = v.uv * UV_Compression_Scale_Offset.xy + UV_Compression_Scale_Offset.zw;
    float4 rows[3];
#if vertex_type == 2
    rows[0] = blended_row(v, weights, 0);
    rows[1] = blended_row(v, weights, 1);
    rows[2] = blended_row(v, weights, 2);
#else
    rows = Nodes[0];
#endif
    v.coord = row_transform(float4(v.coord, 1), rows);
    v.normal = transform_direction(v.normal, rows);
    v.bitangent = transform_direction(v.bitangent, rows);
    v.tangent = transform_direction(v.tangent, rows);
    v.normal = normalize(v.normal);
    v.bitangent = normalize(v.bitangent);
    v.tangent = normalize(v.tangent);
#endif
}

struct AtlasVertex
{
    float2 uv : TEXCOORD1;
};

void emit_surface(SurfaceVertex v, bool unit_w, out SurfaceRaster result, float2 light_uv, out float2 baked_uv)
{
    if (transform_enabled)
        unpack_mesh(v);
    result.uv = v.uv;
    baked_uv = light_uv;
    if (transform_enabled)
    {
        result.position = project_point(v.coord);
        if (unit_w)
            result.position.w = 1;
    }
    else
        result.position = 0;
#ifdef pc
    result.clip_distance = dot(result.position, v_clip_plane);
#endif
}

void albedo_vs(SurfaceVertex v, out SurfaceRaster result)
{
    float2 unused_uv;
    emit_surface(v, true, result, 0, unused_uv);
}

void static_default_vs(SurfaceVertex v, out SurfaceRaster result)
{
    float2 unused_uv;
    emit_surface(v, false, result, 0, unused_uv);
}

void static_per_pixel_vs(SurfaceVertex v, AtlasVertex atlas, out SurfaceRaster result, out AtlasVertex baked)
{
    emit_surface(v, true, result, atlas.uv, baked.uv);
}

ProbeRaster static_sh_vs(SurfaceVertex v)
{
    if (transform_enabled)
        unpack_mesh(v);
    ProbeRaster output;
    output.position = project_point(v.coord);
#ifdef pc
    output.clip_distance = dot(output.position, v_clip_plane);
#endif
    output.normal = v.normal;
    output.uv = v.uv;
    output.tangent = v.tangent;
    output.bitangent = v.bitangent;
    return output;
}
#else
DECL_IMAGE(base_map, 0);
DECL_IMAGE(radiance_map, 1);

float4 surface_color(float2 uv)
{
    float4 texel = READ_IMAGE(base_map, uv);
    texel.rgb *= texel.rgb;
    return texel;
}

CrAccumOut albedo_ps(SurfaceRaster fragment)
{
    return write_accumulation(surface_color(fragment.uv));
}

CrAccumOut static_default_ps(SurfaceRaster fragment)
{
    return write_accumulation(surface_color(fragment.uv) * g_exposure.rrra);
}

CrAccumOut static_per_pixel_ps(SurfaceRaster fragment, float2 baked_uv : TEXCOORD1)
{
    float4 rgba = surface_color(fragment.uv);
    rgba.rgb *= READ_IMAGE(radiance_map, baked_uv).rgb * 0.08;
    return write_accumulation(rgba * g_exposure.rrra);
}

float3 diffuse_reflectance(float2 uv)
{
    float3 base = READ_IMAGE(base_map, uv).rgb;
    return float3(base.r * base.r, base.g * base.g, base.b * base.b);
}

CrAccumOut static_sh_ps(ProbeRaster fragment)
{
    float4 n = float4(fragment.normal, 1);
    float3 first = float3(dot(p_lighting_constant_0, n), dot(p_lighting_constant_1, n), dot(p_lighting_constant_2, n));
    float4 products = n.xyzz * n.yzzx;
    float3 second = float3(dot(p_lighting_constant_3, products), dot(p_lighting_constant_4, products), dot(p_lighting_constant_5, products));
    float difference = n.x * n.x - n.y * n.y;
    float3 last = p_lighting_constant_6.rgb * difference;
    float3 irradiance = first + second + last;
    float3 albedo = diffuse_reflectance(fragment.uv);
    float3 rgb = (irradiance * 0.1) * albedo * g_exposure.x;
    return write_accumulation(float4(max(rgb, 0), 0));
}
#endif
