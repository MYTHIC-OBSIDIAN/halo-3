#ifndef DECORATOR_FX_PACKED_STATE
#define DECORATOR_FX_PACKED_STATE
// Stream order and field widths are part of the GPU particle-pool ABI.
struct ProfileRecord
{
    float4 center;
#ifdef FX_BEAM
    uint2 surface, sizes;
    uint tint;
    uint3 padding;
#else
    uint sizes, tint;
    uint2 padding;
#endif
};

struct TrailRecord
{
    float4 centerAge;
    uint2 velocity, seeds, dimensions, paint;
    uint life, color, birthColor, reserved;
};

struct ParticleRecord
{
    float4 centerSize;
    uint2 velocity, seedsA, seedsB, rotations, clocks;
    uint rates, palette, axis, color, birthColor, reserved;
};

float2 half_pair(uint word) { return f16tof32(uint2(word, word >> 16)); }
float4 half_quad(uint2 pair) { return float4(half_pair(pair.x), half_pair(pair.y)); }
uint half_bits(float2 v) { uint2 bits = f32tof16(v); return bits.x | (bits.y << 16); }
uint2 half_words(float4 v) { return uint2(half_bits(v.xy), half_bits(v.zw)); }
float2 unit_pair(uint word) { return float2(word & 65535, word >> 16) / 65535.0; }
float4 unit_quad(uint2 pair) { return float4(unit_pair(pair.x), unit_pair(pair.y)); }
uint unit_bits(float2 v) { uint2 bits = uint2(saturate(v) * 65535.0 + 0.5); return bits.x | (bits.y << 16); }
uint2 unit_words(float4 v) { return uint2(unit_bits(v.xy), unit_bits(v.zw)); }
float4 unpack_color(uint word) { return ((word >> uint4(16,8,0,24)) & 255) / 255.0; }
uint color_bits(float4 rgba)
{
    uint4 b = uint4(saturate(rgba) * 255.0 + 0.5);
    return (b.a << 24) | (b.r << 16) | (b.g << 8) | b.b;
}
float3 unpack_axis(uint word)
{
    return (int3(word << 22, word << 12, word << 2) >> 22) / 511.0;
}
uint axis_bits(float3 direction)
{
    uint3 s = int3(clamp(direction, -1, 1) * 511.0) & 1023;
    return s.x | (s.y << 10) | (s.z << 20);
}
#endif
