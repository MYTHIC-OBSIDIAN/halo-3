#include "screen_vertex.hlsli"

#ifdef PIXEL_SHADER
#ifdef pc
VK_SLOT(20) cbuffer CubeMapPS
{
    float2 source_size;
    float2 source_size_pad;
    float3 forward;
    float forward_pad;
    float3 up;
    float up_pad;
    float3 left;
    float left_pad;
    float4 param;
};
#define DECL_CUBE(name, slot) \
    TextureCube<float4> LocalTexture_##name : register(t##slot); \
    SamplerState LocalSampler_##name : register(s##slot)
#define READ_CUBE(name, ray) LocalTexture_##name.Sample(LocalSampler_##name, ray)
#else
float3 forward : register(c1);
float3 up : register(c2);
float3 left : register(c3);
float4 param : register(c4);
#define DECL_CUBE(name, slot) samplerCUBE name : register(s##slot)
#define READ_CUBE(name, ray) texCUBE(name, ray)
#endif
DECL_CUBE(source_sampler, 0);

float3 face_ray(float2 uv)
{
    float3 vertical = forward - (2 * uv.y - 1) * up;
    return vertical - (2 * uv.x - 1) * left;
}

float3 unit_ray(float2 uv)
{
    float3 ray = face_ray(uv);
    return ray * (1.0 / sqrt(dot(ray, ray)));
}

float3 cube_coords(float3 ray)
{
    ray.y = -ray.y;
    return ray;
}

float3 unit_cube_coords(float2 uv)
{
    float3 ray = face_ray(uv);
    float inv_length = 1 / sqrt(dot(ray, ray));
#ifdef pc
    float3 dir;
    dir.xz = ray.xz * inv_length;
    dir.y = -(inv_length * ray.y);
    return dir;
#else
    return cube_coords(ray) * inv_length;
#endif
}

float4 sample_face(float3 ray)
{
    return READ_CUBE(source_sampler, cube_coords(ray));
}
#endif
