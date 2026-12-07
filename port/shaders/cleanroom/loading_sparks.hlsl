//@generate screen
//@function vs cc094742ceb65032
//@function ps c6ee298f91d6e449
#ifdef VERTEX_SHADER
#include "loading_geometry.hlsli"
cbuffer MaterialParameters : register(b10)
{
    float4 MP_mat_world_view_proj[4], MP_other_scales, MP_theta_scales, MP_slice_times[65], MP_vertex_timescale;
    bool MP_v_ls_ambient_mode;
    float3 point_size_params;
};
struct SparkVertex
{
    float4 position : SV_Position;
    float4 intensity : COLOR0;
    [[vk::builtin("PointSize")]] float size : PSIZE;
};
SparkVertex default_vs(float4 cell : POSITION, float4 seed : COLOR0)
{
    SparkVertex output;
    float3 polar = float3(MP_theta_scales.x + (cell.x + 0.5) / 64 * MP_theta_scales.y,
        MP_other_scales.x + (cell.z + 0.5) * 0.25 * MP_other_scales.y, (cell.y + 0.5) / 32 * MP_other_scales.z);
    float brightness, diameter;
    if (MP_v_ls_ambient_mode)
    {
        polar += seed.xyz;
        brightness = 0.002;
        diameter = 4 + 50 * abs(seed.x);
    }
    else
    {
        float time = MP_vertex_timescale.w - (2 + MP_slice_times[clamp(int(cell.x), 0, 64)].x + seed.w);
        float life = saturate(abs(time) * (time < 0 ? 1.0 / 3 : 0.5));
        float spread = time < 0 ? life : 0;
        polar += seed.xyz * float3(pow(spread, 4), spread, pow(spread, 3));
        brightness = (cell.w / 255) * (time < 0 ? 0.04 - 0.035 * sqrt(life) : 0.04 * (1 - life));
        diameter = 4;
    }
    output.position = loading_project(loading_cylinder(polar.x, polar.y, polar.z), MP_mat_world_view_proj);
    // PA_SU_POINT_MINMAX clamps the guest diameter before the render target scale.
    // Earlier v2 renderers leave draw-specific fields zero. The loading draw uses
    // the retail defaults of 2..128 guest pixels at native resolution.
    float3 size_params = point_size_params.z > 0 ? point_size_params : float3(2, 128, 1);
    output.size = clamp(diameter / output.position.z, size_params.x, size_params.y) * size_params.z;
    output.intensity = brightness / max(0.25 * output.position.z, 0.25);
    return output;
}
#else
cbuffer MaterialParameters : register(b10) { float4 MP_pixel_inverse_volume; };
Texture2D<float4> LocalTexture_particle_sampler : register(t0);
SamplerState LocalSampler_particle_sampler : register(s0);
float4 default_ps(float4 intensity : COLOR0, float2 coord : POINTCOORD) : SV_Target
{
    return 4 * intensity * MP_pixel_inverse_volume.w * LocalTexture_particle_sampler.Sample(LocalSampler_particle_sampler, coord).a;
}
#endif
