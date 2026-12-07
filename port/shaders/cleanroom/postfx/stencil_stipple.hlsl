//@generate screen
//@stages vs ps
#define PF_CUSTOM_VS
#include "postfx.hlsli"

float4 default_vs(QuadVertex vertex) : PF_POSITION
{
    return float4(vertex.xy, 0.5, 0.5);
}

#ifdef PIXEL_SHADER
#ifdef pc
PF_BUFFER(StencilStipplePS, 1)
{
    PF_PADDED(float, float3, block_size);
    bool odd_bits;
};
#else
float block_size : register(c80);
bool odd_bits : register(b1);
#endif

#ifdef durango
uint4 default_ps(float4 raster : PF_RASTER_SEMANTIC) : SV_Target0
{
    uint2 cell = uint2(raster.xy);
    uint alternating = cell.x ^ cell.y;
    return ((cell.y >> 1) & 1) | (alternating & 2)
         | ((cell.y & 1) << 2) | ((alternating & 1) << 3);
}
#else
float4 default_ps(PF_PIXEL_POSITION raster : PF_RASTER_SEMANTIC) : PF_TARGET
{
    float2 cell = floor(fmod(raster.xy / block_size, 2));
    float coverage;
    if (odd_bits)
        coverage = abs(cell.x - cell.y);
    else
        coverage = cell.y;
    clip(coverage - 0.5);
    return 0;
}
#endif
#endif
