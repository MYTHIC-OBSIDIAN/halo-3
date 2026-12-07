#include "mesh_transform.hlsli"

#ifdef VERTEX_SHADER
float4 default_vs(float3 coord : POSITION0) : SV_Position
{
    return project_volume(coord);
}

// The auxiliary pass carries a user POSITION semantic in the PC ABI.
struct AuxiliaryPosition
{
    float4 clip : POSITION;
};

AuxiliaryPosition albedo_vs(float3 coord : POSITION0)
{
    AuxiliaryPosition output;
    output.clip = project_volume(coord);
    return output;
}
#else
#ifdef pc
#define RASTER_COORD float4 raster : SV_Position
VK_SLOT(18) cbuffer DynamicLightPS
{
    float4 k_ps_constant_shadow_alpha;
    bool dynamic_light_shadowing;
};
VK_SLOT(20) cbuffer ShadowApplyPS
{
    float4x4 view_inverse_matrix;
    float4 occlusion_spheres[40];
    int occlusion_spheres_count;
};
#else
#define RASTER_COORD float2 raster : VPOS
float4 k_ps_constant_shadow_alpha : register(c11);
float4x4 view_inverse_matrix : register(c100);
float4 p_tiling_vpos_offset : register(c108);
float4 occlusion_spheres[40] : register(c114);
int occlusion_spheres_count : register(i1);
#endif

DECL_IMAGE(zbuffer, 0);
DECL_IMAGE(shadow, 1);
DECL_IMAGE(normal_buffer, 2);

float2 screen_coords(float2 raster)
{
#if defined(pc) && defined(SC_PORT_RETAIL)
    return floor(raster);
#elif defined(pc)
    return raster;
#else
    return raster + p_tiling_vpos_offset.xy;
#endif
}

#ifdef pc
#define READ_SCREEN(name, coord) LocalTexture_##name.Load(int3(coord, 0))
#else
#define READ_SCREEN(name, coord) READ_IMAGE(name, ((coord) * p_lighting_constant_6.xy + p_lighting_constant_6.zw))
#endif

float receiver_cosine(float2 raster)
{
    float3 normal = READ_SCREEN(normal_buffer, raster).xyz * 2 - 1;
    return dot(normal, p_lighting_constant_9.xyz);
}

float2 view_ray(float2 raster, float4 scale_bias)
{
    return raster * scale_bias.xy + scale_bias.zw;
}

float blend_shadow(float opacity, float visible)
{
    float transmission = saturate(1.01 - opacity + visible * opacity);
    return transmission * transmission;
}

CrAccumOut shadow_output(float depth, float transparency)
{
    float3 fog = -depth * p_lighting_constant_3.rgb + p_lighting_constant_4.rgb;
    return write_accumulation(float4(fog * g_exposure.x, transparency));
}

#include "shadow_filter.hlsli"

CrAccumOut default_ps(RASTER_COORD)
{
    float2 xy = screen_coords(raster.xy);
    float z = READ_SCREEN(zbuffer, xy).r;
    float distance_z = 1.0 / (z * p_lighting_constant_8.x + p_lighting_constant_8.y);
    float4 camera = float4(view_ray(xy, p_lighting_constant_7) * distance_z, distance_z, 1);
    float3 projected = float3(dot(camera, p_lighting_constant_0), dot(camera, p_lighting_constant_1), dot(camera, p_lighting_constant_2));

    float incidence = receiver_cosine(xy);
    float fade = saturate(projected.z * 2 - 1);
    fade *= fade;
    float angular_fade = saturate(incidence);
    float opacity = k_ps_constant_shadow_alpha.r * (1 - fade * fade) * angular_fade;
    float transparency = 1;
#ifndef pc
    [predicateBlock]
#endif
    if (opacity > 0.001)
    {
        float slope = 0;
#ifdef SHADOW_SLOPE_BIAS
        float cosine = max(incidence, 0.242535625);
        slope = sqrt(1 - cosine * cosine) / cosine + 0.2;
#endif
        transparency = blend_shadow(opacity, visibility(projected, slope * p_lighting_constant_8.z));
    }
    return shadow_output(distance_z, transparency);
}

CrAccumOut albedo_ps(RASTER_COORD)
{
    float2 xy = screen_coords(raster.xy);
    float z = READ_SCREEN(zbuffer, xy).r;
    float4 screen = float4(view_ray(xy, p_lighting_constant_7), z, 1);
    float4 world = mul(screen, view_inverse_matrix);
    float3 location = world.xyz / world.w;
    float visible = 1;
    [loop]
    for (int i = 0; i < occlusion_spheres_count; ++i)
    {
#ifdef pc
        uint slot = 2u * i;
#else
        // The console loop register supplies the address increment.
        int slot = i;
#endif
        float3 center = occlusion_spheres[slot].xyz;
        float3 axis = occlusion_spheres[slot + 1].xyz;
        float minor_radius = occlusion_spheres[slot].w;
        float major_radius = occlusion_spheres[slot + 1].w;
        float3 offset = center - location;
        float range = length(offset);
        float3 lateral = cross(offset, p_lighting_constant_9.xyz);
        float lateral_range = length(lateral);
        float alignment = abs(dot(lateral / lateral_range, axis));
        float radius = lerp(minor_radius, major_radius, alignment);
        float coverage = saturate(1 - 0.3 * max(lateral_range / radius, 0.5));
        float3 direction = offset / range;
        float influence = saturate(1 - 0.2 * range / minor_radius);
        influence *= saturate(-0.2 + 1.2 * dot(direction, p_lighting_constant_9.xyz));
        visible *= 1 - coverage * influence;
    }
    float incidence = receiver_cosine(xy);
    float opacity = k_ps_constant_shadow_alpha.x * saturate(0.6 + 0.4 * incidence);
    float transparency = 1;
    if (opacity > 0.001)
        transparency = blend_shadow(opacity, visible);
    return shadow_output(z, transparency);
}
#endif
