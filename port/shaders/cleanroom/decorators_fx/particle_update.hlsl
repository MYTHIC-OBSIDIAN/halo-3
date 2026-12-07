//@stages vs ps cs
//@generate s_particle_vertex
#include "vk_binding.hlsli"
#if defined(COMPUTE_SHADER) || (defined(VERTEX_SHADER) && !defined(pc))
#define FX_PARTICLE 1
#define FX_PROPERTY_BUFFER ParticleEmitter
#define FX_PROPERTY_VK 2
#define FX_PROPERTY_SLOT b1
#define FX_PROPERTY_COUNT 13
#define FX_INPUT_OFFSET 0
#ifdef pc
FX_VK(1) cbuffer ParticleUpdateVS : register(b0)
{
    float4 timing, reservedStream;
    float4x3 tilePlacement, tileInverse, weatherPlacement, weatherInverse;
    float4 gravity, drag, spinDrag;
    bool wrapEnabled, collisionEnabled;
};
FX_VK(3) cbuffer ParticleState : register(b2) { float4 emitter[27]; };
#ifdef PARTICLE_UPDATE_ROWS
FX_VK(4) cbuffer ParticleIndex : register(b3) { uint4 particle_rows; };
#else
FX_VK(4) cbuffer ParticleIndex : register(b3) { uint2 particle_index_range; };
#endif
#include "packed_state.hlsli"
RWStructuredBuffer<ParticleRecord> particlePool : register(u0);
Texture2D<float4> LocalTexture_sampler_weather_occlusion : register(t1);
SamplerState LocalSampler_sampler_weather_occlusion : register(s1);
#else
#define FX_PROPERTY_REGISTER c168
#define FX_RAMP_REGISTER c160
#define FX_CURVE_REGISTER c60
float4 emitter[27] : register(c184);
float4 timing : register(c21);
float4x3 tilePlacement : register(c23);
float4x3 tileInverse : register(c26);
float4x3 weatherInverse : register(c32);
float4 gravity : register(c252);
float4 drag : register(c253);
float4 spinDrag : register(c254);
bool wrapEnabled : register(b20);
bool collisionEnabled : register(b21);
sampler2D weather : register(s1);
#include "pool_fetch.hlsli"
#define FX_STREAM_REGISTER c36
#define FX_DRAIN_REGISTER c22
#include "state_export.hlsli"
#endif
#include "property_curves.hlsli"

void advance_particle(int id)
{
#ifdef pc
    ParticleRecord r = particlePool[id];
    float4 center = r.centerSize, motion = half_quad(r.velocity);
    float4 seeds = unit_quad(r.seedsA), moreSeeds = unit_quad(r.seedsB);
    float4 rotation = unit_quad(r.rotations), clocks = half_quad(r.clocks);
    float2 rates = half_pair(r.rates), palette = unit_pair(r.palette);
    float4 tint = unpack_color(r.color);
#else
    float4 fields[FX_PLANES];
    fetch_fields(id, fields);
    float4 center=fields[0], motion=fields[1], seeds=fields[2], moreSeeds=fields[3];
    float4 rotation=fields[4], clocks=fields[5], tint=fields[9];
    float2 rates=fields[6].xy, palette=fields[7].xy;
#endif
    float dt = center.w >= 0 ? timing.x : 0;
    clocks.z += dt * clocks.y;
    CurveInput inputs;
    inputs.age = clocks.z;
    inputs.randomA = seeds;
    inputs.randomB = moreSeeds;
    inputs.birth = clocks.x;
    // Seed every lane so the Xenos compiler can retain the property loop.
    float v[13] = (float[13])0;
    [loop] for (int i=0; i<13; ++i) v[i] = property_value(i, inputs);
    if (inputs.age < 1)
    {
        center.xyz += motion.xyz * dt;
        motion.xyz += property_ramp(11, v[11], true) * dt;
        motion.z -= gravity.x * dt;
        motion.xyz -= saturate(drag.x * dt) * motion.xyz;
        rates.x -= saturate(spinDrag.x * dt) * rates.x;
        rotation = frac(float4(rotation.x + rates.x*dt, v[7], rotation.z + rates.y*dt, v[8]));
        tint = float4(property_ramp(0,v[0],false) * property_ramp(3,v[3],false), v[1]*v[5]);
        center.w = v[2] * v[6];
        motion.w = v[10];
        clocks.w = v[4];
        palette = saturate(float2(v[9],v[12])) * fxLast;
    }
    if (wrapEnabled)
    {
        float3 uvw = frac(mul(float4(center.xyz,1), tileInverse));
        center.xyz = mul(float4(uvw,1), tilePlacement);
    }
    if (collisionEnabled)
    {
        float3 projection = mul(float4(center.xyz,1), weatherInverse);
#ifdef pc
        float z = LocalTexture_sampler_weather_occlusion.SampleLevel(LocalSampler_sampler_weather_occlusion, projection.xy, 0).r;
#else
        float z = tex2Dlod(weather, float4(projection.xy,0,0)).r;
#endif
        if (z < projection.z) tint.a = 0;
    }
#ifdef pc
    r.centerSize = center;
    r.velocity = half_words(motion);
    r.seedsA = unit_words(seeds);
    r.seedsB = unit_words(moreSeeds);
    r.rotations = unit_words(rotation);
    r.clocks = half_words(clocks);
    r.rates = half_bits(rates);
    r.palette = unit_bits(palette);
    r.axis = axis_bits(unpack_axis(r.axis));
    r.color = color_bits(tint);
    r.birthColor = color_bits(unpack_color(r.birthColor));
    r.reserved = 0;
    particlePool[id] = r;
#else
    fields[0] = center; fields[1] = motion; fields[4] = rotation; fields[5] = clocks;
    fields[6].xy = rates; fields[7].xy = palette; fields[9] = tint;
    export_fields(id, fields);
#endif
}
#ifdef pc
[numthreads(64,1,1)]
void default_cs(uint threadId : SV_DispatchThreadID)
{
#ifdef PARTICLE_UPDATE_ROWS
    uint row = particle_rows[threadId >> 4];
    uint lane = threadId & 15;
    if (lane < (row & 31)) advance_particle((row >> 5) + lane);
#else
    uint id = particle_index_range.x + threadId;
    if (id < particle_index_range.y) advance_particle(id);
#endif
}
#else
void default_vs(int id : INDEX) { advance_particle(id); }
#endif
#elif defined(PIXEL_SHADER)
#include "simulation_pixel.hlsli"
#endif
