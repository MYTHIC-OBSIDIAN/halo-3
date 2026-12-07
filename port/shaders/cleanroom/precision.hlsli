#ifndef CR_PRECISION_HLSLI
#define CR_PRECISION_HLSLI

// Local fragment arithmetic only. Keep constant buffers, varyings and texture
// coordinates in their ABI types. DXC uses 32-bit types with RelaxedPrecision.
#if defined(__spirv__) && defined(PIXEL_SHADER)
typedef min16float cr_half;
typedef min16float3 cr_half3;
typedef min16float4 cr_half4;
#else
typedef float cr_half;
typedef float3 cr_half3;
typedef float4 cr_half4;
#endif

#endif
