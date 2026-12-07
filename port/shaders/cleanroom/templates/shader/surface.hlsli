// Pixel-side interface shared with the lighting entries. Define entry_point and
// the category_* tag fields before including this file.
#ifndef SC_SURFACE_HLSLI
#define SC_SURFACE_HLSLI
#include "material.hlsli"
#include "albedo.hlsli"
#include "parallax.hlsli"
#include "bump_mapping.hlsli"
#include "alpha_test.hlsli"
#include "self_illumination.hlsli"
#include "envmap.hlsli"
#include "blend_mode.hlsli"

struct ScSurface
{
    float4 pigment;
    float3 normal;
    float2 uv;
    float coverage;
};

#if SC_GBUFFER
ScSurface sc_make_surface(float2 uv, float3x3 frame, float3 eye)
{
    ScSurface s;
    s.uv = sc_displace(uv, mul(frame, normalize(eye)));
    s.coverage = sc_coverage(s.uv);
    s.normal = sc_world_normal(s.uv, frame);
    s.pigment = sc_albedo(s.uv, s.normal);
    return s;
}
#endif
#endif
