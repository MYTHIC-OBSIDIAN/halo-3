//@generate screen
//@function vs 61a7a7a91aa404fb
//@function ps 5b7f87ab572e4269
struct LineVertex { float4 position : SV_Position; float4 profile : TEXCOORD2; };
#ifdef VERTEX_SHADER
#include "loading_geometry.hlsli"
cbuffer MaterialParameters : register(b10)
{
    float4 MP_mat_world_view_proj[4], MP_other_scales, MP_theta_scales, MP_line_constants[8];
    bool MP_v_ls_superstructure_mode;
};
LineVertex default_vs(float4 p : POSITION, float4 color : COLOR)
{
    LineVertex v;
    float3 world;
    if (MP_v_ls_superstructure_mode)
    {
        // Glyph vertices span six columns around a sector and 248 rows from pole to pole.
        float latitude = MP_theta_scales.z + (p.y / 248) * MP_theta_scales.w;
        float longitude = MP_theta_scales.x + (p.x / 6) * MP_theta_scales.y;
        world = loading_cylinder(longitude, MP_other_scales.x * cos(latitude), MP_other_scales.y * sin(latitude));
        v.profile = color.x * MP_other_scales.z / 256;
    }
    else
    {
        float fraction = p.x / 64;
        float angle = MP_theta_scales.x + fraction * MP_theta_scales.y;
        world = loading_cylinder(angle, MP_other_scales.x + p.z * 0.25 * MP_other_scales.y, p.y / 32 * MP_other_scales.z);
        float2 endpoints = MP_line_constants[clamp(int(color.x), 0, 7)].xy;
        v.profile = lerp(endpoints.x, endpoints.y, fraction);
    }
    v.position = loading_project(world, MP_mat_world_view_proj);
    return v;
}
#else
cbuffer MaterialParameters : register(b10) { float4 MP_pixel_inverse_volume, MP_pixel_timescale; bool MP_p_ls_superstructure_mode; };
float4 default_ps(LineVertex v) : SV_Target
{
    if (MP_p_ls_superstructure_mode) return v.profile.x * MP_pixel_inverse_volume.w;
    float age = MP_pixel_timescale.z - v.profile.x;
    float intensity = age <= 0.001 ? age * 400 : (age < 0.01 ? 0.4 - (age - 0.001) / 0.045 : 0.2 - 0.1 * saturate((age - 0.01) / 0.49));
    return float4((intensity * MP_pixel_inverse_volume.w).xxx, step(0, age));
}
#endif
