#include "vertex_frame.hlsli"

#define WT_MESH_s_world_vertex 0
#define WT_MESH_s_rigid_vertex 1
#define WT_MESH_s_skinned_vertex 2
#define WT_MESH WT_JOIN(WT_MESH_,vertex_type)

#if WT_DYNAMIC
#ifdef pc
cbuffer DynamicLightClipVS WT_BUFFER(b5) { float4 v_dynamic_light_clip_plane[6]; };
cbuffer ShadowProjVS WT_BUFFER(b6) { float4x4 Shadow_Projection; };
#else
float4x4 Shadow_Projection : register(c240);
#endif
#endif

#if WT_MESH
#ifdef pc
cbuffer VertexCompressionVS WT_BUFFER(b15)
{
    float4 Position_Compression_Scale, Position_Compression_Offset, UV_Compression_Scale_Offset;
};
cbuffer SkinningVS : register(b12) { float4 Nodes[70][3]; };
#else
float4 Position_Compression_Scale : register(c12);
float4 Position_Compression_Offset : register(c13);
float4 UV_Compression_Scale_Offset : register(c14);
float4 Nodes[70][3] : register(c16);
bool v_always_true : register(b0);
#endif
#endif

struct MeshInput
{
    float3 pos : POSITION;
    float2 uv : TEXCOORD0;
    float3 n : NORMAL;
    float3 t : TANGENT;
    float3 b : BINORMAL;
#if WT_MESH == 2
#ifdef pc
    uint4 joints : BLENDINDICES;
#else
    float4 joints : BLENDINDICES;
#endif
    float4 weights : BLENDWEIGHT;
#endif
#if WT_PASS == 3 || WT_PASS == 13
    float2 atlas : TEXCOORD1;
#elif WT_PASS == 4
    float4 intensity : TEXCOORD3;
    float4 sh0 : TEXCOORD4;
    float4 sh1 : TEXCOORD5;
    float4 sh2 : TEXCOORD6;
    float4 sh3 : TEXCOORD7;
#endif
};

struct MeshOutput
{
    float4 clip : WT_CLIP_POSITION;
#ifdef pc
#if WT_DYNAMIC
    float4 planes0 : SV_ClipDistance0;
    float2 planes1 : SV_ClipDistance1;
#else
    float plane : SV_ClipDistance;
#endif
#endif
#if WT_PASS == 13
    float2 atlas : TEXCOORD0;
    float3 n : TEXCOORD1;
    float2 uv : TEXCOORD2;
    float3 t : TEXCOORD3;
    float3 b : TEXCOORD4;
    float3 eye : TEXCOORD5;
#else
#if WT_PASS == 4 || WT_PASS == 1
    float4 uv : TEXCOORD0;
#else
    float2 uv : TEXCOORD0;
#endif
#if WT_PASS == 1
    float4 n : TEXCOORD1;
#else
    float3 n : TEXCOORD1;
#endif
    float3 b : TEXCOORD2;
    float3 t : TEXCOORD3;
#if WT_PASS == 3
    float4 atlas : TEXCOORD4;
    float3 eye : TEXCOORD5;
#elif WT_PASS != 1
    float3 eye : TEXCOORD4;
#endif
#if WT_DYNAMIC
    float4 shadow : TEXCOORD5;
#endif
#if WT_PASS == 4
    float4 red : TEXCOORD5;
    float4 green : TEXCOORD6;
    float4 blue : TEXCOORD7;
    float3 sun : TEXCOORD8;
    float4 transmission : COLOR0;
#elif WT_PASS != 1
    float3 transmission : COLOR0;
    float3 scatter : COLOR1;
#endif
#endif
};

float3 unpack_rgbe(float4 packed)
{
#ifdef pc
    float4 signed_rgbe = packed; // The PC vertex layout binds the retail signed-normalized stream.
#else
    float4 signed_rgbe = packed*2-1;
#endif
    return signed_rgbe.rgb * exp2(signed_rgbe.a*31.75);
}

#if WT_PASS == 17
#define WT_MESH_ENTRY dynamic_light_cine_vs
#else
#define WT_MESH_ENTRY WT_JOIN(entry_point,_vs)
#endif
MeshOutput WT_MESH_ENTRY(MeshInput v)
{
#if WT_PASS == 13
    float3 debug_eye = WT_CAMERA-v.pos;
#endif
#if WT_MESH
    [branch] if (v_always_true)
    {
        float3x4 transform;
#if WT_MESH == 2
        uint4 j = min(v.joints, 69u);
        float wsum = v.weights.x + v.weights.y + v.weights.z + v.weights.w;
        float4 weights = wsum > 0.0 ? (v.weights / wsum) : float4(1.0, 0.0, 0.0, 0.0);
        [unroll] for (int row = 0; row < 3; ++row)
            transform[row] = (weights.x > 0.0 ? weights.x * Nodes[j.x][row] : 0.0)
                           + (weights.y > 0.0 ? weights.y * Nodes[j.y][row] : 0.0)
                           + (weights.z > 0.0 ? weights.z * Nodes[j.z][row] : 0.0)
                           + (weights.w > 0.0 ? weights.w * Nodes[j.w][row] : 0.0);
#else
        transform = float3x4(Nodes[0][0],Nodes[0][1],Nodes[0][2]);
#endif
        v.pos = mul(transform,float4(v.pos*Position_Compression_Scale.xyz + Position_Compression_Offset.xyz,1));
        v.uv = v.uv*UV_Compression_Scale_Offset.xy + UV_Compression_Scale_Offset.zw;
        v.t = normalize(mul((float3x3)transform,v.t));
        v.b = normalize(mul((float3x3)transform,v.b));
        v.n = normalize(mul((float3x3)transform,v.n));
    }
#endif
    MeshOutput o;
    o.clip = mul(float4(v.pos,1),View_Projection);
    o.t = v.t;
    o.b = v.b;
#ifdef pc
#if WT_DYNAMIC
    [unroll] for (int i = 0; i < 4; ++i)
        o.planes0[i] = dot(o.clip,v_dynamic_light_clip_plane[i]);
    o.planes1 = float2(dot(o.clip,v_dynamic_light_clip_plane[4]),dot(o.clip,v_dynamic_light_clip_plane[5]));
#else
    o.plane = dot(o.clip,v_clip_plane);
#endif
#endif
#if WT_PASS == 1
    o.uv = float4(v.uv,1,1);
    o.n = float4(v.n,o.clip.w);
#else
    o.n = v.n;
#if WT_PASS == 13
    o.eye = debug_eye;
#else
    o.eye = WT_CAMERA-v.pos;
#endif
#if WT_PASS == 4
    float3 scatter;
    atmospheric_light(v.pos,o.transmission.xyz,scatter);
    o.uv = float4(v.uv,scatter.xy);
    o.transmission.w = scatter.z;
    o.sun = unpack_rgbe(v.intensity);
    float3 a = unpack_rgbe(v.sh0), b = unpack_rgbe(v.sh1), c = unpack_rgbe(v.sh2), d = unpack_rgbe(v.sh3);
    o.red = float4(a.r,b.r,c.r,d.r);
    o.green = float4(a.g,b.g,c.g,d.g);
    o.blue = float4(a.b,b.b,c.b,d.b);
#else
    o.uv = v.uv;
#if WT_PASS == 13
    o.atlas = v.atlas;
#else
    atmospheric_light(v.pos,o.transmission,o.scatter);
#if WT_PASS == 3
    o.atlas = float4(v.atlas,0,0);
#elif WT_DYNAMIC
    o.shadow = mul(float4(v.pos,1),Shadow_Projection);
#endif
#endif
#endif
#endif
    return o;
}
