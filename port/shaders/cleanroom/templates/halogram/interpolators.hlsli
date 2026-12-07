// Keep the unused varyings in the signature. Both the Xenos interpolator table
// and Vulkan locations depend on the order of the vertex shader outputs.
struct HgPixel
{
    float4 position : HG_POSITION;
#ifdef pc
#if HG_DYNAMIC
    float4 clipA : SV_ClipDistance0;
    float2 clipB : SV_ClipDistance1;
#else
    float clipPlane : SV_ClipDistance;
#endif
#if HG_PASS == 4 || HG_PASS == 5
    float4 uv : TEXCOORD0;
#elif HG_PASS == 1
    float2 uv : TEXCOORD0;
#else
    float3 uv : TEXCOORD0;
#endif
#else
#if HG_PASS == 5
    float3 uv : TEXCOORD0;
#else
    float2 uv : TEXCOORD0;
#endif
#endif

#if HG_PASS == 1 || HG_DYNAMIC
#if defined(pc) && HG_PASS == 1
    float4 normal : TEXCOORD1;
#else
    float3 normal : TEXCOORD1;
#endif
    float3 bitangent : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 toEye : TEXCOORD4;
#if HG_DYNAMIC
    float4 projection : TEXCOORD5;
#endif
#elif HG_PASS == 4
    float3 toEye : TEXCOORD1;
    float3 tangent : TEXCOORD2;
#ifdef pc
    float4 normal : TEXCOORD3;
#else
    float3 normal : TEXCOORD3;
#endif
    float3 bitangent : TEXCOORD4;
    float4 probeR : TEXCOORD5;
    float4 probeG : TEXCOORD6;
    float4 probeB : TEXCOORD7;
    float3 dominant : TEXCOORD8;
#else
#if HG_PASS == 14
    float3 irradiance : TEXCOORD1;
    float3 toEye : TEXCOORD2;
#endif
    float3 normal : TEXCOORD3;
    float3 bitangent : TEXCOORD4;
    float3 tangent : TEXCOORD5;
#if HG_PASS == 3
#ifdef pc
    float4 lightmap : TEXCOORD6;
#else
    float2 lightmap : TEXCOORD6_centroid;
#endif
    float3 toEye : TEXCOORD7;
#elif HG_PASS != 14
    float3 toEye : TEXCOORD6;
#if HG_PASS != 5
    float4 transfer : TEXCOORD7;
#endif
#endif
#endif

#if HG_STATIC || HG_PASS == 14
#if defined(pc) && HG_PASS == 4
    float4 transmission : COLOR0;
#else
    float3 transmission : COLOR0;
    float3 scatter : COLOR1;
#endif
#endif
};
