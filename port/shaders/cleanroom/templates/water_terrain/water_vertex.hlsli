#include "vertex_frame.hlsli"
#include "water_varyings.hlsli"

// The shared vertex layout takes the wave and shore modes from the material buffer.
// Specialized PC surface programs select both modes during compilation.
#if !defined(pc) || (WT_WAVE == 0 && WT_VARIANT != 100111021 && (WT_PASS != 3 || WT_VARIANT != 100111001))
#define WT_SHARED_WATER_VARIANT 1
#else
#define WT_SHARED_WATER_VARIANT 0
#endif
#ifdef pc
cbuffer WaterPS WT_BUFFER(b14)
{
    float4 k_water_view_depth_constant;
    bool k_is_lightmap_exist, k_is_water_interaction, k_is_water_tessellated, k_is_camera_underwater;
};
cbuffer WaterSharedVS WT_BUFFER(b18)
{
    float k_ripple_buffer_radius;
    float3 k_ripple_buffer_radius_pad;
    float2 k_ripple_buffer_center, k_ripple_buffer_center_pad;
};
cbuffer MaterialParameters : register(b10)
{
#if WT_WAVE == 0
    float4 MP_wave_displacement_array_xform, MP_time_warp, MP_wave_height;
    float4 MP_wave_slope_array_xform, MP_time_warp_aux, MP_wave_height_aux;
    float4 MP_displacement_range_x, MP_displacement_range_y, MP_displacement_range_z;
    float4 MP_choppiness_forward, MP_choppiness_backward, MP_choppiness_side;
#endif
    float4 MP_wave_visual_damping_distance;
#if WT_SHARED_WATER_VARIANT || WT_SHAPE == 2
    float4 MP_globalshape_infuence_depth;
#endif
#if WT_SHARED_WATER_VARIANT
    float4 MP_category_global_shape, MP_category_waveshape;
#endif
};
Texture2D<float4> GlobalTexture_vs_tex_ripple_buffer_slope_height : register(t3);
SamplerState GlobalSampler_vs_tex_ripple_buffer_slope_height : register(s3);
#define WT_RIPPLE_HEIGHT(uv) GlobalTexture_vs_tex_ripple_buffer_slope_height.SampleLevel(GlobalSampler_vs_tex_ripple_buffer_slope_height,uv,0).r
#if WT_WAVE == 0
Texture2DArray<float4> MT_wave_displacement_array : register(t2);
SamplerState MS_wave_displacement_array : register(s0);
#endif
#if WT_SHARED_WATER_VARIANT
#ifdef __spirv__
Texture2D<float4> MT_global_shape_texture : register(t4);
#else
// Shape and ripple share the vertex-stage texture slot with distinct samplers.
#define MT_global_shape_texture GlobalTexture_vs_tex_ripple_buffer_slope_height
#endif
SamplerState MS_global_shape_texture : register(s1);
#define WT_PAINT_SHAPE(uv,lod) MT_global_shape_texture.SampleLevel(MS_global_shape_texture,uv,lod).xy
#endif
#else
float face_offset : register(c131);
bool k_is_water_interaction : register(b101);
bool k_is_water_tessellated : register(b102);
bool screenshot : register(b104);
float k_ripple_buffer_radius : register(c133);
float2 k_ripple_buffer_center : register(c134);
float4 MP_wave_displacement_array_xform : register(c250);
float4 MP_time_warp : register(c251);
float4 MP_wave_height : register(c12);
float4 MP_wave_slope_array_xform : register(c13);
float4 MP_time_warp_aux : register(c14);
float4 MP_wave_height_aux : register(c129);
float4 MP_displacement_range_x : register(c128);
float4 MP_displacement_range_y : register(c136);
float4 MP_displacement_range_z : register(c137);
float4 MP_choppiness_forward : register(c16);
float4 MP_choppiness_backward : register(c17);
float4 MP_choppiness_side : register(c18);
float4 MP_wave_visual_damping_distance : register(c19);
float4 MP_globalshape_infuence_depth : register(c20);
float4 MP_category_global_shape : register(c21);
float4 MP_category_waveshape : register(c22);
sampler2D ripple_field : register(s1);
sampler3D MT_wave_displacement_array : register(s2);
sampler2D MT_global_shape_texture : register(s3);
#define WT_RIPPLE_HEIGHT(uv) tex2Dlod(ripple_field,float4(uv,0,0)).r
#define WT_PAINT_SHAPE(uv,lod) tex2Dlod(MT_global_shape_texture,float4(uv,0,lod)).xy
#endif

#if WT_SHARED_WATER_VARIANT
#define WT_VERTEX_SHAPE MP_category_global_shape.x
#define WT_VERTEX_WAVE MP_category_waveshape.x
#else
#define WT_VERTEX_SHAPE WT_SHAPE
#define WT_VERTEX_WAVE WT_WAVE
#endif
#include "water_mesh.hlsli"

#if WT_SHARED_WATER_VARIANT || WT_WAVE == 0
float3 ocean_frame(float2 uv, float4 transform, float phase, float mip)
{
    uv = uv * transform.xy + transform.zw;
#ifdef pc
    uint width, height, frames;
    MT_wave_displacement_array.GetDimensions(width,height,frames);
    const float fetch_bias = 1.5f / 1024.0f;
    uv += fetch_bias / float2(width, height);
    float z = (phase + fetch_bias / frames) * frames - 0.5f;
    float f0 = floor(z);
    float l0 = f0 - frames * floor(f0 / frames);
    float l1 = (f0 + 1) - frames * floor((f0 + 1) / frames);
    float3 a = MT_wave_displacement_array.SampleLevel(MS_wave_displacement_array, float3(uv, l0), mip).rgb;
    float3 b = MT_wave_displacement_array.SampleLevel(MS_wave_displacement_array, float3(uv, l1), mip).rgb;
    return lerp(a, b, z - f0);
#else
    return tex3Dlod(MT_wave_displacement_array,float4(uv,phase,mip)).rgb;
#endif
}
#endif

WaterFragment WT_JOIN(entry_point,_vs)(WaterMesh mesh)
{
    WaterCorner v = mesh_corner(mesh);
    float3 ray = WT_CAMERA - v.pos.xyz;
    float distance_ws = length(ray);
    float damping = distance_ws / MP_wave_visual_damping_distance.x;
    float mip = 1.0f + damping;
    // Clamp texture LOD while preserving the exported slope attenuation.
#if defined(pc) && defined(__spirv__)
    float sample_mip = max(1.0f, damping);
#else
    float sample_mip = mip;
#endif
    float2 shape = 1;
#if WT_SHARED_WATER_VARIANT
    if (WT_VERTEX_SHAPE == 1)
    {
        float2 uv = v.shore.xy;
#if defined(pc) && defined(__spirv__)
        uint width, height;
        MT_global_shape_texture.GetDimensions(width, height);
        uv += (1.5f / 1024.0f) / float2(width, height);
#endif
        shape = WT_PAINT_SHAPE(uv, sample_mip);
    }
#endif
#if WT_SHARED_WATER_VARIANT || WT_SHAPE == 2
    if (WT_VERTEX_SHAPE == 2)
        shape.x = saturate(v.local.y/MP_globalshape_infuence_depth.x);
#endif
    float2 ripple_uv = 0;
    if (k_is_water_interaction)
    {
        float2 xy = (v.pos.xy-WT_CAMERA.xy)/k_ripple_buffer_radius;
        ripple_uv = saturate((xy*rsqrt(length(xy))+k_ripple_buffer_center)*.5+.5);
    }
    float2 height_bounds = float2(0,1);
    float2 normal_scale = 0;
#if WT_SHARED_WATER_VARIANT || WT_WAVE == 0
    if (WT_VERTEX_WAVE == 0)
        normal_scale = sqrt(shape.x*float2(MP_wave_height.x,MP_wave_height_aux.x));
#endif
    if (k_is_water_tessellated)
    {
        float3 offset = 0;
#if WT_SHARED_WATER_VARIANT || WT_WAVE == 0
        if (WT_VERTEX_WAVE == 0)
        {
            float lod = sample_mip;
#ifndef pc
            if (screenshot) lod = 0;
#endif
            float3 range = float3(MP_displacement_range_x.x,MP_displacement_range_y.x,MP_displacement_range_z.x);
            float3 a = ocean_frame(v.uv.xy,MP_wave_displacement_array_xform,MP_time_warp.x,lod);
            float3 b = ocean_frame(v.uv.xy,MP_wave_slope_array_xform,MP_time_warp_aux.x,lod);
            float scale = sqrt(MP_wave_displacement_array_xform.x*MP_wave_displacement_array_xform.y);
            offset = ((a-.5)*MP_wave_height.x + (b-.5)*MP_wave_height_aux.x) * range * v.local.x / scale;
            offset.xy *= shape.y * float2(offset.x < 0 ? MP_choppiness_forward.x : MP_choppiness_backward.x, MP_choppiness_side.x);
            offset.z *= shape.x;
            height_bounds = float2(offset.z,.5*v.local.x*range.z*(MP_wave_height.x+MP_wave_height_aux.x)/scale);
        }
#endif
        if (k_is_water_interaction)
        {
            float ripple = 2*WT_RIPPLE_HEIGHT(ripple_uv)-1;
            offset /= 1+3*abs(ripple);
            offset.z += .1*ripple*min(1,.1+10*v.local.y);
        }
        v.pos.xyz += offset.x*v.t.xyz + offset.y*v.b.xyz + offset.z*v.n.xyz;
        v.pos.w = 1;
    }
    WaterFragment o;
    o.screen = mul(v.pos,View_Projection);
    o.clip_pos = o.screen;
    o.uv = float4(v.uv.xyz,mip);
    o.eye = float4(normalize(ray),distance_ws);
    o.world = v.pos;
    o.t = v.t;
    o.b = v.b;
    o.n = v.n;
#ifdef pc
    o.world.w = v.local.y;
    o.t.w = normal_scale.x;
    o.b.w = normal_scale.y;
#else
    o.wave_info = float4(normal_scale,0,v.local.y);
#endif
    o.shore = float4(v.shore.xy,height_bounds*10);
    o.atlas = float4(v.atlas.xy,ripple_uv);
    atmospheric_light(v.pos.xyz,o.extinction.rgb,o.scatter.rgb);
    o.extinction.a = 0;
    o.scatter.a = 0;
    return o;
}
