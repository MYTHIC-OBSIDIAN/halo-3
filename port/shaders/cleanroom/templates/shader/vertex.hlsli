#include "deform.hlsli"
#include "atmosphere.hlsli"

#ifndef pc
float4 v_lighting_constant_0 : register(c240);
float4 v_lighting_constant_1 : register(c241);
float4 v_lighting_constant_2 : register(c242);
float4 v_lighting_constant_3 : register(c243);
float4 v_lighting_constant_4 : register(c244);
float4 v_lighting_constant_5 : register(c245);
float4 v_lighting_constant_6 : register(c246);
float4 v_lighting_constant_7 : register(c247);
float4 v_lighting_constant_8 : register(c248);
float4 v_lighting_constant_9 : register(c249);
float4x4 Shadow_Projection : register(c240);
#endif

float cr_bilinear_sh(float3 a, float3 b, float3 mixed, float3 diagonal)
{
    return dot(a*b.yzx + b*a.yzx, mixed) + dot(a*b,diagonal);
}

#if CR_PASS >= 6 && CR_PASS <= 8
float4 cr_transfer(float3 n, float3x3 basis, float4 low, float4 high, float last)
{
    float mean = dot(v_lighting_constant_0.rgb,1.0/3);
    float3 gradient = (v_lighting_constant_1.xyz + v_lighting_constant_2.xyz + v_lighting_constant_3.xyz)/3;
    float received = low.x * mean;
    float incident = 0.886227 * mean;
#if CR_PASS >= 7
    float3 local = mul(gradient,basis);
    received = dot(float4(mean,local.y,-local.z,local.x),low);
    incident -= 1.023328 * dot(n,gradient);
#endif
#if CR_PASS == 8
    float3 mixed = (v_lighting_constant_4.xyz + v_lighting_constant_5.xyz + v_lighting_constant_6.xyz)/3;
    float4 diagonal = (v_lighting_constant_7 + v_lighting_constant_8 + v_lighting_constant_9)/3;
    float3x3 axes = transpose(basis);
    float3 x = axes[0], y = axes[1], z = axes[2];
    float4 rotated;
    rotated.x = -cr_bilinear_sh(x,y,mixed,diagonal.xyz);
    rotated.y = cr_bilinear_sh(y,z,mixed,diagonal.xyz);
    rotated.z = -1.7320508*(dot(z*z.yzx,mixed) + 0.5*dot(float4(z*z,1.0/3),diagonal));
    rotated.w = cr_bilinear_sh(x,z,mixed,diagonal.xyz);
    float axial = -dot(x*x.yzx-y*y.yzx,mixed)-dot((x*x-y*y)*0.5,diagonal.xyz);
    received += dot(rotated,high) + last*axial;
    incident -= 0.858086*dot(n*n.yzx,mixed) + 0.429043*dot(float4(n*n,1.0/3),diagonal);
#endif
    received = max(received,0.01);
    return float4(received/max(incident/3.14159265,0.01), received, low.x*3.14159265/0.886227,
                  min(dot(n,-normalize(v_lighting_constant_1.xyz+v_lighting_constant_2.xyz+v_lighting_constant_3.xyz)),received));
}
#endif

float3 cr_unpack_probe(float4 rgbe)
{
#if defined(pc) && !defined(SC_PORT_RETAIL)
    rgbe = rgbe*2-1;
#endif
    return rgbe.rgb * exp2(rgbe.a * 31.75);
}

#if CR_PASS == 11
void shadow_apply_vs(CrMeshVertex v,out float4 position : CR_POSITION,out float3 world : TEXCOORD0,
                     out float2 uv : TEXCOORD1,out float3 normal : TEXCOORD3,out float3 shadow : TEXCOORD4,
                     out float3 trans : COLOR0,out float3 haze : COLOR1)
{
    float3x3 basis;
    position = cr_project(v,basis);
    world = v.location;
    uv = v.uv;
    normal = v.n;
    cr_atmosphere(CR_EYE,world,trans,haze);
    shadow = mul(float3x4(v_lighting_constant_0,v_lighting_constant_1,v_lighting_constant_2),float4(world,1));
}
#elif CR_PASS == 10
void shadow_generate_vs(CrMeshVertex v,out float4 position : CR_POSITION,out float2 uv : TEXCOORD1)
{
    float3x3 basis;
    position = cr_project(v,basis);
    uv = v.uv;
}
#else
#define CR_VS_ENTRY CR_JOIN(entry_point,_vs)
#if CR_PASS == 17
#undef CR_VS_ENTRY
#define CR_VS_ENTRY dynamic_light_cine_vs
#endif
CrLightingVaryings CR_VS_ENTRY(CrMeshVertex v
#if CR_PASS == 3 || CR_PASS == 13
    , float2 chart : TEXCOORD1
#elif CR_PASS == 4
    , float4 sun : TEXCOORD3, float4 dc : TEXCOORD4, float4 a : TEXCOORD5
    , float4 b : TEXCOORD6, float4 c : TEXCOORD7
#elif CR_PASS == 14
    , float3 bakedColor : TEXCOORD3
#elif CR_PASS == 6
#ifdef pc
    , float visibility : BLENDWEIGHT1
#else
    , float vertexIndex : INDEX
#endif
#elif CR_PASS == 7
    , float4 transfer : BLENDWEIGHT1
#elif CR_PASS == 8
    , float3 q0 : BLENDWEIGHT1, float3 q1 : BLENDWEIGHT2, float3 q2 : BLENDWEIGHT3
#endif
)
{
    CrLightingVaryings o;
#if CR_PASS == 12
    float2 planar = (v.location.xy - 0.5) * Position_Compression_Scale.xy;
    o.distortion = float4(dot(v.n,CR_LEFT),dot(v.n,CR_UP),atan2(planar.x,planar.y),
        acos(v.location.z-0.5)*(Position_Compression_Scale.z/length(Position_Compression_Scale.xy)));
#elif CR_PASS == 13
    o.toEye = CR_EYE - v.location;
#endif
    float3x3 basis;
    o.position = cr_project(v,basis);
#if CR_PASS == 9 || CR_PASS == 17
    o.shadow = mul(float4(v.location,1),Shadow_Projection);
#ifdef pc
    [unroll] for (int i=0; i<4; ++i) o.clipA[i] = dot(o.position,v_dynamic_light_clip_plane[i]);
    o.clipB = float2(dot(o.position,v_dynamic_light_clip_plane[4]),dot(o.position,v_dynamic_light_clip_plane[5]));
#endif
#else
    CR_SET_CLIP(o);
#endif
#if CR_PASS == 12
    o.uv = float4(v.uv,0,length(v.location-CR_EYE));
#else
    o.uv.xy = v.uv;
    o.n.xyz = v.n;
    o.b = v.b;
    o.t = v.t;
#if CR_PASS != 13
    o.toEye = CR_EYE - v.location;
#endif
#if CR_PASS == 3 || CR_PASS == 13
#if CR_PASS == 3 && defined(pc)
    o.chart = float4(chart,0,0);
#else
    o.chart = chart;
#endif
#elif CR_PASS == 14
    o.color = bakedColor;
#elif CR_PASS == 4
    float3 l0 = cr_unpack_probe(dc), l1 = cr_unpack_probe(a);
    float3 l2 = cr_unpack_probe(b), l3 = cr_unpack_probe(c);
    o.red = float4(l0.r,l1.r,l2.r,l3.r);
    o.green = float4(l0.g,l1.g,l2.g,l3.g);
    o.blue = float4(l0.b,l1.b,l2.b,l3.b);
    o.sun = cr_unpack_probe(sun);
#elif CR_PASS == 5
    o.uv.z = dot(v.n, -normalize(v_lighting_constant_1.xyz+v_lighting_constant_2.xyz+v_lighting_constant_3.xyz));
#elif CR_PASS == 6
#ifndef pc
    float address = vertexIndex * 0.25;
    float4 group;
    asm { vfetch group,address,blendweight1 };
    float4 mask = (frac(address) == float4(0.75,0.5,0.25,0));
    float visibility = dot(mask,group);
#endif
    o.transfer = cr_transfer(v.n,basis,float4(visibility,0,0,0),0,0);
#elif CR_PASS == 7
#if defined(pc) && !defined(SC_PORT_RETAIL)
    transfer = transfer*2-1;
#endif
    o.transfer = cr_transfer(v.n,basis,transfer,0,0);
#elif CR_PASS == 8
    o.transfer = cr_transfer(v.n,basis,float4(q0,q1.x),float4(q1.yz,q2.xy),q2.z);
#endif
#ifdef pc
#if CR_PASS == 1 || CR_PASS == 2 || CR_PASS == 4
    o.n.w = o.position.w;
#elif CR_PASS == 5
    o.uv.w = o.position.w;
#elif CR_PASS != 13
    o.uv.z = o.position.w;
#endif
#endif
#if (CR_PASS >= 3 && CR_PASS <= 8) || CR_PASS == 14
    float3 fog;
    cr_atmosphere(CR_EYE, v.location, o.trans.xyz, fog);
#if CR_PASS == 4 && defined(pc)
    o.uv.zw = fog.xy;
    o.trans.w = fog.z;
#else
    o.haze = fog;
#endif
#endif
#endif
    return o;
}
#endif
