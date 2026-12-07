#include "vk_binding.hlsli"
#ifdef COMPUTE_SHADER
#include "packed_state.hlsli"
#ifdef FX_TRAIL
#define SPAWN_RECORD TrailRecord
FX_VK(2) cbuffer ContrailIndex { uint2 contrail_index_range; };
#define FX_INDEX_RANGE contrail_index_range
#else
#define SPAWN_RECORD ParticleRecord
FX_VK(1) cbuffer ParticleIndex { uint2 particle_index_range; };
#define FX_INDEX_RANGE particle_index_range
#endif
StructuredBuffer<uint> scatterMap : register(t4);
StructuredBuffer<SPAWN_RECORD> incoming : register(t5);
RWStructuredBuffer<SPAWN_RECORD> pool : register(u0);

[numthreads(64,1,1)]
void default_cs(uint threadId : SV_DispatchThreadID)
{
    uint source = FX_INDEX_RANGE.x + threadId;
    if (source < FX_INDEX_RANGE.y)
    {
        uint address = scatterMap[source];
        pool[(address & 65535u) + 16u * (address >> 16)] = incoming[source];
    }
}
#elif defined(VERTEX_SHADER) && !defined(pc)
#include "pool_fetch.hlsli"
#define FX_STREAM_REGISTER c0
#define FX_DRAIN_REGISTER c32
#include "state_export.hlsli"
void default_vs(int id : INDEX, float2 address : TEXCOORD1)
{
    float4 f[FX_PLANES];
    fetch_fields(id, f);
    export_fields(address.x + address.y * 16, f);
}
#elif defined(PIXEL_SHADER)
#include "simulation_pixel.hlsli"
#endif
