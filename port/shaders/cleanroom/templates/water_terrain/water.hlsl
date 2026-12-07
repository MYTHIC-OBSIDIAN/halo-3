// WT_VARIANT is a leading 1 followed by the eight water tuple digits.
// The two surface passes share fragment math and differ in vertex processing.
#define WT_WATER
#ifndef WT_VARIANT
#if defined(category_waveshape) && defined(category_foam)
#define WT_VARIANT (100000000 + category_waveshape*10000000 + category_watercolor*1000000 + \
    category_reflection*100000 + category_refraction*10000 + category_bankalpha*1000 + \
    category_appearance*100 + category_global_shape*10 + category_foam)
#else
#define WT_VARIANT 100111000
#endif
#endif
#ifndef entry_point
#define entry_point static_per_pixel
#endif
#include "pass.hlsli"
#define WT_WAVE WT_DIGIT(10000000)
#define WT_COLOR WT_DIGIT(1000000)
#define WT_BANK WT_DIGIT(1000)
#define WT_SHAPE WT_DIGIT(10)
#define WT_FOAM WT_DIGIT(1)

#if WT_PASS == 15
#include "water_tessellation.hlsli"
#elif WT_PASS == 3 || WT_PASS == 4
#ifdef VERTEX_SHADER
#if !defined(WT_WATER_PATCH) || defined(DOMAIN_SHADER)
#include "water_vertex.hlsli"
#else
#include "water_mesh.hlsli"
#endif
#ifdef WT_WATER_PATCH
#include "water_patch.hlsli"
#endif
#else
#include "frame.hlsli"
#include "material_bindings.hlsli"
#include "incident_light.hlsli"

#ifdef pc
cbuffer WaterPS WT_BUFFER(b14)
{
    float4 k_water_view_depth_constant;
    bool k_is_lightmap_exist, k_is_water_interaction, k_is_water_tessellated, k_is_camera_underwater;
};
cbuffer WaterSharedPS WT_BUFFER(b19)
{
    float4x4 k_water_view_xform_inverse;
    float4 k_water_player_view_constant;
    float4 k_ps_camera_position;
    float k_ps_underwater_murkiness;
    float3 k_ps_underwater_murkiness_pad;
    float3 k_ps_underwater_fog_color;
};
Texture2D<float4> depth_buffer : register(t18);
Texture2D<float4> GlobalTexture_scene_ldr_texture : register(t15);
SamplerState GlobalSampler_scene_ldr_texture : register(s15);
Texture2D<float4> GlobalTexture_tex_ripple_buffer_slope_height : register(t10);
SamplerState GlobalSampler_tex_ripple_buffer_slope_height : register(s10);
#else
bool k_is_lightmap_exist : register(b100);
bool k_is_water_interaction : register(b101);
bool k_is_camera_underwater : register(b103);
float4x4 k_water_view_xform_inverse : register(c213);
float4 k_water_player_view_constant : register(c218);
float k_ps_underwater_murkiness : register(c220);
float3 k_ps_underwater_fog_color : register(c221);
sampler2D depth_buffer : register(s11);
sampler2D GlobalTexture_scene_ldr_texture : register(s10);
sampler2D GlobalTexture_tex_ripple_buffer_slope_height : register(s1);
#endif

#include "water_varyings.hlsli"
#include "water_waves.hlsli"
#include "water_refraction.hlsli"

float4 crest_foam(WaterFragment f, float ripple)
{
#if WT_FOAM == 1 || WT_FOAM == 3
    float threshold = MP_foam_height.x;
    float crest = saturate((f.shore.z-threshold) / saturate(f.shore.w-threshold));
    ripple = max(ripple,pow(crest,MP_foam_pow.x));
#endif
#if WT_FOAM == 2 || WT_FOAM == 3
    ripple = max(ripple,WT_PLAIN(global_shape_texture,f.shore.xy).b);
#endif
    float4 foam = float4(0,0,0,ripple);
#ifndef pc
    [branch]
#endif
    if (ripple > .002)
    {
        foam = WT_SAMPLE(foam_texture,material_uv(f.uv.xy,MP_foam_texture_xform)) *
               WT_SAMPLE(foam_texture_detail,material_uv(f.uv.xy,MP_foam_texture_detail_xform));
        foam.a *= ripple;
    }
    return foam;
}

ColorPair WT_JOIN(entry_point,_ps)(WaterFragment f)
{
    float3 ndc = f.clip_pos.xyz / f.clip_pos.w;
    float2 uv = water_screen_uv(ndc.xy);
    Waves wave = surface_waves(f);
    float3 n = wave.normal_ws;
    float3 probe = 1;
#ifndef pc
    [branch]
#endif
    if (k_is_lightmap_exist)
        probe = saturate(WT_PROBE_PAIR(lightprobe_texture_array,f.atlas.xy,0,p_lightmap_compress_constant_0.x));

#if WT_COLOR || WT_BANK == 2
    float4 painted = WT_SAMPLE(watercolor_texture,f.shore.xy);
#endif
#if WT_COLOR
    float3 dye = painted.rgb * MP_watercolor_coefficient.x;
#else
    float3 dye = MP_water_color_pure.rgb;
#endif
    float depth = water_depth(uv);
    Refraction transmitted = refract_water(f,ndc,uv,depth,wave,dye*probe);
    float4 foam = crest_foam(f,wave.foam);
    float3 ray = reflect(-f.eye.xyz,n);
    ray.z = abs(ray.z);
#ifdef pc
    float4 sky = WT_SAMPLE(environment_map,ray);
#else
    float4 sky = texCUBE(MT_environment_map,ray);
#endif
    float3 sun = saturate(probe - MP_shadow_intensity_mark.x);
    float cut = MP_sunspot_cut.x;
    float intensity = saturate(sky.a-cut)*dot(sun,sun) + min(sky.a,cut);
    float3 reflection = sky.rgb * intensity * MP_reflection_coefficient.x;
    float3 diffuse = MP_water_diffuse.rgb * saturate(n.z) * probe;
    [branch] if (!MP_no_dynamic_lights.x)
    {
        float3 direct, highlight;
        local_lighting(f.world.xyz,n,-f.eye.xyz,20,direct,highlight);
        diffuse += direct * MP_water_diffuse.rgb;
        reflection += highlight;
    }
    float facing = saturate(dot(f.eye.xyz,n * (k_is_camera_underwater ? -1 : 1)));
    float fresnel = MP_fresnel_coefficient.x + (1-MP_fresnel_coefficient.x)*pow(1-facing,2.5);
    float3 surface = lerp(transmitted.rgb,reflection,fresnel) + diffuse;
    float bed_weight = transmitted.transparency * (1-fresnel);
#if WT_BANK != 0
#if WT_BANK == 2
    float coverage = saturate(painted.a);
#elif defined(pc)
    float coverage = saturate(f.world.w / MP_bankalpha_infuence_depth.x);
#else
    float coverage = saturate(f.wave_info.w / MP_bankalpha_infuence_depth.x);
#endif
    surface = lerp(transmitted.bed,surface,coverage);
    bed_weight = (1-coverage) + bed_weight*coverage;
#endif
    surface = lerp(surface,foam.rgb * probe,foam.a);
    bed_weight *= 1-foam.a;
    // The scene color already includes fog and exposure.
    float3 through = transmitted.bed * bed_weight;
    surface = ((surface-through)*f.extinction.rgb + f.scatter.rgb*(1-bed_weight)) * g_exposure.x + through;
    [branch] if (k_is_camera_underwater)
    {
        float visibility = .5*saturate(1-water_fog(k_ps_underwater_murkiness,f.eye.w));
        surface = lerp(k_ps_underwater_fog_color,surface,visibility);
    }
    return store_radiance(float4(surface,1));
}
#endif
#else
#error Unsupported water pass
#endif
