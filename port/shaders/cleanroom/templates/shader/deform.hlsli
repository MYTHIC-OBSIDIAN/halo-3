#ifndef CR_MESH_DEFORM
#define CR_MESH_DEFORM

#include "hlsl_vertex_types.hlsli"
#ifdef pc
#include "vertex_globals.hlsli"
#define CR_DEFORM_ENABLED v_always_true
#define CR_EYE View._m03_m13_m23
#define CR_LEFT View._m01_m11_m21
#define CR_UP View._m02_m12_m22
#else
float4 Position_Compression_Scale : register(c12);
float4 Position_Compression_Offset : register(c13);
float4 UV_Compression_Scale_Offset : register(c14);
float3 CR_EYE : register(c7);
float3 CR_LEFT : register(c5);
float3 CR_UP : register(c6);
bool CR_DEFORM_ENABLED : register(b0);
float4 Nodes[70][3] : register(c16);
float4x4 View_Projection : register(c0);
#endif

#define CR_NODE(i,r) Nodes[i][r]

float4 cr_project(inout CrMeshVertex v, out float3x3 basis)
{
    basis = float3x3(1,0,0, 0,1,0, 0,0,1);
#if CR_FORMAT != 0 && CR_FORMAT != 3
    [branch] if (CR_DEFORM_ENABLED)
    {
        float3 local = v.location * Position_Compression_Scale.xyz + Position_Compression_Offset.xyz;
        v.uv = v.uv * UV_Compression_Scale_Offset.xy + UV_Compression_Scale_Offset.zw;
        float3x4 m;
#if CR_FORMAT == 2 || CR_FORMAT == 5
        uint4 j = min(v.joints, 69u);
        float wsum = dot(v.weights, 1.0);
        float4 w = wsum > 0.0 ? (v.weights / wsum) : float4(1.0, 0.0, 0.0, 0.0);
        [unroll] for (int r = 0; r < 3; ++r)
            m[r] = (w.x > 0.0 ? CR_NODE(j.x, r) * w.x : 0.0)
                 + (w.y > 0.0 ? CR_NODE(j.y, r) * w.y : 0.0)
                 + (w.z > 0.0 ? CR_NODE(j.z, r) * w.z : 0.0)
                 + (w.w > 0.0 ? CR_NODE(j.w, r) * w.w : 0.0);
#else
        m = float3x4(CR_NODE(0,0), CR_NODE(0,1), CR_NODE(0,2));
#endif
        v.location = mul(m, float4(local,1));
        basis = (float3x3)m;
#if CR_FORMAT == 1 || CR_FORMAT == 2
        v.n = normalize(mul(basis,v.n));
        v.b = normalize(mul(basis,v.b));
        v.t = normalize(mul(basis,v.t));
#endif
    }
#endif
    return mul(float4(v.location,1),View_Projection);
}
#endif
