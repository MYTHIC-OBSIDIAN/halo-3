// One rendered water corner, after mesh and water-specific streams are joined.
struct WaterCorner
{
    float4 pos, uv, t, b, n, local, shore, atlas;
};

#ifdef pc
struct WaterMesh
{
    float4 p0 : POSITION0;
    float4 p1 : POSITION1;
    float4 p2 : POSITION2;
    float4 p3 : POSITION3;
    float4 p4 : POSITION4;
    float4 p5 : POSITION5;
    float4 p6 : POSITION6;
    float4 p7 : POSITION7;
    float4 e0 : TEXCOORD0;
    float3 e1 : TEXCOORD1;
    float4 q0 : NORMAL0;
    float4 q1 : NORMAL1;
    float4 q2 : NORMAL2;
    float4 q3 : NORMAL3;
    float2 q4 : NORMAL4;
    float3 bary : TEXCOORD2;
};

WaterCorner mesh_corner(WaterMesh m)
{
    WaterCorner v = (WaterCorner)0;
    float3 w = m.bary.zyx;
    v.pos = float4(w.x*m.p0.xyz + w.y*m.p3.yzw + w.z*float3(m.p6.zw,m.p7.x),1);
    v.uv.xy = w.x*float2(m.p0.w,m.p1.x) + w.y*m.p4.xy + w.z*m.p7.yz;
    v.t.xyz = normalize(w.x*m.p1.yzw + w.y*float3(m.p4.zw,m.p5.x) + w.z*float3(m.p7.w,m.e0.xy));
    v.b.xyz = -normalize(w.x*m.p2.xyz + w.y*m.p5.yzw + w.z*float3(m.e0.zw,m.e1.x));
    v.n.xyz = normalize(cross(v.t.xyz,v.b.xyz));
    v.atlas.xy = w.x*float2(m.p2.w,m.p3.x) + w.y*m.p6.xy + w.z*m.e1.yz;
    v.local.xyz = w.x*m.q0.xyz + w.y*float3(m.q1.zw,m.q2.x) + w.z*m.q3.xyz;
    v.shore.xyz = w.x*float3(m.q0.w,m.q1.xy) + w.y*m.q2.yzw + w.z*float3(m.q3.w,m.q4);
    return v;
}
#else
struct WaterMesh
{
    int face : INDEX;
    float3 bary : BARYCENTRIC;
    int subdivision : QUADID;
};
WaterCorner unpack_corner(float2 indices)
{
    float mesh_index = indices.x, water_index = indices.y;
    float4 vertex_pos, main_uv, tangent_ws, bitangent_ws, atlas_uv, controls, painted_uv;
    asm {
        vfetch vertex_pos, mesh_index, position0
        vfetch main_uv, mesh_index, texcoord0
        vfetch tangent_ws, mesh_index, tangent0
        vfetch bitangent_ws, mesh_index, binormal0
        vfetch atlas_uv, mesh_index, texcoord1
        vfetch controls, water_index, position1
        vfetch painted_uv, water_index, position3
    };
    WaterCorner v;
    v.pos = vertex_pos;
    v.uv = main_uv;
    v.t = tangent_ws;
    v.b = -bitangent_ws;
    v.atlas = atlas_uv;
    v.local = controls;
    v.shore = painted_uv;
#if WT_PASS == 4
    float4 mesh_normal;
    asm { vfetch mesh_normal, mesh_index, normal0 };
    v.n = mesh_normal;
#else
    v.n = 0;
#endif
    return v;
}
WaterCorner mesh_corner(WaterMesh m)
{
#if WT_PASS == 3
    int face = m.face + face_offset;
#else
    float face = floor((m.bary.x+.3)/3);
#endif
    float4 ix0, ix1, ix2;
    asm {
        vfetch ix0, face, color0
        vfetch ix1, face, color1
        vfetch ix2, face, color2
    };
#if WT_PASS == 4
    float corner = floor(m.bary.x-face*3+.1);
    return unpack_corner(ix0.xy*(corner==0) + ix1.xy*(corner==1) + ix2.xy*(corner==2));
#else
    float3 w = m.bary * (m.subdivision == 0) + m.bary.zxy * (m.subdivision == 1) +
               m.bary.yzx * (m.subdivision == 2) + m.bary.xzy * (m.subdivision == 4) +
               m.bary.yxz * (m.subdivision == 5) + m.bary.zyx * (m.subdivision == 6);
    WaterCorner a = unpack_corner(ix0.xy), b = unpack_corner(ix1.xy), c = unpack_corner(ix2.xy);
    WaterCorner v;
#define WT_INTERPOLATE(field) v.field = w.z*a.field + w.y*b.field + w.x*c.field
    WT_INTERPOLATE(pos);
    WT_INTERPOLATE(uv);
    WT_INTERPOLATE(local);
    WT_INTERPOLATE(shore);
    WT_INTERPOLATE(atlas);
    WT_INTERPOLATE(t);
    WT_INTERPOLATE(b);
#undef WT_INTERPOLATE
    v.t = normalize(v.t);
    v.b = normalize(v.b);
    v.n = float4(normalize(cross(v.t.xyz,v.b.xyz)),0);
    return v;
#endif
}
#endif
