#include "vk_binding.hlsli"
#if defined(COMPUTE_SHADER) || (defined(VERTEX_SHADER) && !defined(pc))
#define FX_CURVE_REGISTER c16
#define FX_RAMP_REGISTER c116
#define FX_PROPERTY_REGISTER c132
#define FX_STREAM_REGISTER c124
#define FX_PROPERTY_VK 14
#define FX_PROPERTY_SLOT b0

#ifdef FX_BEAM
#define FX_PROPERTY_COUNT 8
#define FX_PROPERTY_BUFFER Beam
#define FX_INPUT_OFFSET 14
#define FX_PLANES 4
#define FX_DRAIN_REGISTER c140
#ifdef pc
FX_VK(15) cbuffer BeamState : register(b1) { float4 emitter[26]; };
FX_VK(16) cbuffer BeamStrip : register(b2) { float stripRows[8]; };
FX_VK(17) cbuffer BeamIndex : register(b3) { uint2 beam_index_range; };
#define FX_INDEX_RANGE beam_index_range
#else
float4 emitter[26] : register(c141);
float stripRows[8] : register(c167);
#endif
#else
#define FX_PROPERTY_COUNT 4
#define FX_PROPERTY_BUFFER LightVolume
#define FX_INPUT_OFFSET 8
#define FX_PLANES 3
#define FX_DRAIN_REGISTER c136
#ifdef pc
FX_VK(15) cbuffer LightVolumeState : register(b1) { float4 emitter[18]; };
FX_VK(16) cbuffer LightVolumeStrip : register(b2) { float profileCount; float stripRows[8]; };
FX_VK(17) cbuffer LightVolumeIndex : register(b3) { uint2 light_volume_index_range; };
#define FX_INDEX_RANGE light_volume_index_range
#else
float4 emitter[18] : register(c137);
float stripRows[8] : register(c156);
#endif
#endif
#include "property_curves.hlsli"

#ifdef pc
#include "packed_state.hlsli"
RWStructuredBuffer<ProfileRecord> profiles : register(u0);
#else
#include "state_export.hlsli"
#endif

void build_profile(int id)
{
    CurveInput inputs = (CurveInput)0;
#ifdef FX_BEAM
    inputs.age = id == emitter[4].x - 1 ? 1 : id * emitter[5].x;
    float3 pos = emitter[11].xyz + emitter[12].xyz * (emitter[3].x + emitter[6].x * inputs.age);
    const int widthId = 2, intensityId = 7, colorId = 3;
#else
    inputs.age = id / (emitter[3].x - 1);
    float3 pos = emitter[6].xyz + emitter[7].xyz * (emitter[2].x + emitter[4].x * id);
    const int widthId = 0, intensityId = 3, colorId = 1;
#endif
    // Seed every lane so the Xenos compiler can retain the property loop.
    float values[FX_PROPERTY_COUNT] = (float[FX_PROPERTY_COUNT])0;
    [loop] for (int k = 0; k < FX_PROPERTY_COUNT; ++k) values[k] = property_value(k, inputs);
    float4 location = float4(pos, inputs.age);
    float4 tint = float4(property_ramp(colorId, values[colorId], false), values[colorId+1]);
    float4 sizes = float4(values[widthId], values[intensityId], 0, 0);
#ifdef FX_BEAM
    float4 surface = float4(values[1], values[5], values[6], 0);
    int within = floor(fmod(id + 0.5, 16.0));
#else
    int within = round(id % 16);
#endif
    int dest = (int)stripRows[(int)round(id / 16)] * 16 + within;
#ifdef pc
    ProfileRecord o = (ProfileRecord)0;
    o.center = location;
    o.tint = color_bits(tint);
#ifdef FX_BEAM
    o.sizes = half_words(sizes);
    o.surface = unit_words(surface);
#else
    o.sizes = half_bits(sizes.xy);
#endif
    profiles[dest] = o;
#else
#ifdef FX_BEAM
    float4 output[4] = {location, surface, sizes, tint};
#else
    float4 output[3] = {location, sizes, tint};
#endif
    export_fields(dest, output);
#endif
}

#ifdef pc
[numthreads(64,1,1)]
void default_cs(uint threadId : SV_DispatchThreadID)
{
    uint id = FX_INDEX_RANGE.x + threadId;
    if (id < FX_INDEX_RANGE.y) build_profile(id);
}
#else
void default_vs(int id : INDEX) { build_profile(id); }
#endif
#elif defined(PIXEL_SHADER)
#include "simulation_pixel.hlsli"
#endif
