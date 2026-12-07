//@generate screen
//@function vs 078cb3a41d5bf05d
//@function ps dbf6758b46d09c75
struct VolumeFragment
{
    float4 position : SV_Position;
    float3 cell : TEXCOORD0;
    float4 face : TEXCOORD1;
    float3 weight : TEXCOORD2;
    float2 detail : TEXCOORD3;
};

#ifdef VERTEX_SHADER
#include "loading_geometry.hlsli"
cbuffer MaterialParameters : register(b10)
{
    float4 MP_mat_world_view_proj[4], MP_theta_scales, MP_other_scales, MP_egg_scales;
};
VolumeFragment default_vs(float4 p : POSITION, float4 face : COLOR0)
{
    VolumeFragment v;
    v.cell = p.xyz / float3(64, 32, 4);
    float angle = MP_theta_scales.x + v.cell.x * MP_theta_scales.y;
    float radius = MP_other_scales.x + v.cell.z * MP_other_scales.y;
    v.position = loading_project(loading_cylinder(angle, radius, v.cell.y * MP_other_scales.z), MP_mat_world_view_proj);
    v.face = face;
    v.weight = float3(p.w, face.w, MP_theta_scales.z + v.cell.x * MP_theta_scales.w);
    v.detail = float2(MP_egg_scales.x + v.cell.x * MP_egg_scales.y, 1.1875 - p.y * 0.05);
    return v;
}
#else
cbuffer MaterialParameters : register(b10)
{
    float4 MP_pixel_inverse_volume, MP_pixel_timescale, MP_pixel_volume, MP_slice_times[65];
};
Texture3D<float4> LocalTexture_volume_sampler : register(t0);
Texture2D<float4> LocalTexture_mask_sampler : register(t1), LocalTexture_cell_sampler : register(t2), LocalTexture_egg_sampler : register(t3);
SamplerState LocalSampler_volume_sampler : register(s0), LocalSampler_mask_sampler : register(s1), LocalSampler_cell_sampler : register(s2), LocalSampler_egg_sampler : register(s3);

float2 cell_light(float3 coord, float face, float pattern)
{
    float clock = LocalTexture_volume_sampler.Sample(LocalSampler_volume_sampler, coord).a
                + MP_slice_times[clamp(int(coord.x * 64), 0, 64)].x + 2;
    float age = MP_pixel_timescale.w - clock;
    float rim = age < 0.25 ? 0.05 + 0.8 * age : (age < 1 ? 0.25 - (age - 0.25) * (0.2 / 0.75) : 0.05 - 0.03 * saturate((age - 1) * 0.5));
    float core = age < 0.25 ? 40 * (age - 0.25) : (age < 1 ? (age - 0.25) * (2.0 / 3) : 0.5 + 0.5 * saturate((age - 1) * 0.5));
    float mask = LocalTexture_mask_sampler.Sample(LocalSampler_mask_sampler, coord.yz).a;
    float coverage = face * step(0, age);
    float light = max(0, lerp(core, saturate(4 * age), pattern)) * rim * mask;
    return coverage * float2(light * MP_pixel_inverse_volume.w, 1);
}
float4 default_ps(VolumeFragment v) : SV_Target
{
    float3 adjacent = v.cell - v.face.xyz * MP_pixel_inverse_volume.xyz;
    float3 f = frac(v.cell * MP_pixel_volume.xyz);
    float3 axis = abs(v.face.xyz);
    float2 uv = f.yz * axis.x + f.xz * axis.y + f.xy * axis.z;
    float pattern = LocalTexture_cell_sampler.Sample(LocalSampler_cell_sampler, uv).a;
    float detail = LocalTexture_egg_sampler.Sample(LocalSampler_egg_sampler, v.detail).a;
    float2 light = cell_light(v.cell, v.weight.x, pattern) + cell_light(adjacent, v.weight.y, pattern);
    return light.xxxy * (v.weight.z * (1 - detail));
}
#endif
