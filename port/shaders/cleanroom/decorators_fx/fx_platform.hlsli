#ifndef DECORATORS_FX_PLATFORM
#define DECORATORS_FX_PLATFORM
#ifndef pc
#define SV_Position POSITION
#define SV_VertexID INDEX
#define SV_Target0 COLOR0
#define SV_Target1 COLOR1
#endif
// The PC compiler compacts DXIL cbuffers per entry. Vulkan pack bindings
// retain gaps between register groups, including groups unused by an entry.
#ifdef FX_DECORATOR
#define FX_ATMOSPHERE_SLOT 4
#define FX_COMPRESSION_SLOT 16
#elif defined(FX_TRAIL_DRAW)
#define FX_ATMOSPHERE_SLOT 4
#define FX_EXPOSURE_VS_SLOT 3
#else
#define FX_ATMOSPHERE_SLOT 3
#define FX_EXPOSURE_VS_SLOT 2
#define FX_COMPRESSION_SLOT 15
#endif
#ifdef __spirv__
#define GlobalPS GlobalPS : register(b0)
#if defined(FX_DECORATOR) || defined(FX_TRAIL_DRAW)
#define ExposurePS ExposurePS : register(b9)
#define ViewVS ViewVS : register(b2)
#else
#define ExposurePS ExposurePS : register(b8)
#define ViewVS ViewVS : register(b1)
#endif
#if defined(FX_DECORATOR)
#define MiscPS MiscPS : register(b13)
#define LightingPS LightingPS : register(b11)
#elif defined(FX_TRAIL_DRAW)
#define MiscPS MiscPS : register(b12)
#else
#define MiscPS MiscPS : register(b11)
#define LightingPS LightingPS : register(b9)
#endif
#define PostProcessPS PostProcessPS : register(b14)
#endif
#include "../cleanroom_abi.hlsli"

#ifdef pc
#define FX_TEX(name, slot) CR_DECL_SAMPLER_2D(name, slot)
#define FX_READ(name, coord) LocalTexture_##name.Sample(LocalSampler_##name, coord)
#define FX_BIASED(name, coord) LocalTexture_##name.SampleBias(LocalSampler_##name, coord, ps_global_mip_bias)
#define FX_SCREEN float4 screenPixel : SV_Position
#else
#define FX_TEX(name, slot) sampler2D name : register(s##slot)
#define FX_READ(name, coord) tex2D(name, coord)
#define FX_BIASED(name, coord) tex2D(name, coord)
#define FX_SCREEN float2 screenPixel : VPOS
#endif

#ifdef PIXEL_SHADER
float3 fx_sqrt(float3 x)
{
#ifdef pc
    return x <= 0 ? 0 : sqrt(x);
#else
    return sqrt(x);
#endif
}

CrAccumOut fx_accumulate(float4 color)
{
    CrAccumOut result;
    result.ldr = float4(color.rgb, color.a * g_exposure.w);
    result.hdr = float4(color.rgb / g_exposure.y, color.a * g_exposure.z);
    if (LDR_gamma2) result.ldr.rgb = fx_sqrt(result.ldr.rgb);
    if (HDR_gamma2) result.hdr.rgb = fx_sqrt(result.hdr.rgb);
    return result;
}
#endif
#endif
