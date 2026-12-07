#include "fx_platform.hlsli"
#ifdef VERTEX_SHADER
#ifdef pc
FX_VK(FX_EXPOSURE_VS_SLOT) cbuffer ExposureVS { float4 fxExposure, luminousExposure; };
#define CAMERA_FORWARD View._m00_m10_m20
#define CAMERA_LEFT View._m01_m11_m21
#define CAMERA_UP View._m02_m12_m22
#define FX_FLAG(word, bit) (((uint)(word) & (1u << (bit))) != 0)
#else
float4 fxExposure : register(c232);
float4 luminousExposure : register(c239);
float3 CAMERA_FORWARD : register(c4);
float3 CAMERA_LEFT : register(c5);
float3 CAMERA_UP : register(c6);
#define FX_FLAG(word, bit) (frac(floor((word) / (1 << (bit))) * 0.5) != 0)
#endif
#include "atmosphere.hlsli"
#endif
#ifdef PIXEL_SHADER
FX_TEX(base_map, 0);
float threshold_alpha(float cutoff, float alpha)
{
    float halfLevel = (cutoff + 1) * 0.5;
    return halfLevel * saturate((alpha-cutoff)/(halfLevel-cutoff)) + saturate(alpha-halfLevel);
}
#endif
