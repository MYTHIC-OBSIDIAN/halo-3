#ifndef SC_BUMP_HLSLI
#define SC_BUMP_HLSLI
#if SC_NORMAL
#if category_bump_mapping
#ifndef pc
float2 sc_fetch_slopes(sampler2D source, float2 uv)
{
    float4 slopes;
    asm { tfetch2D slopes, uv, source, FetchValidOnly = false };
    return slopes.xy;
}
#define SC_SLOPE(name,uv) sc_fetch_slopes(SC_P(name),SC_UV(name,uv))
#else
#define SC_SLOPE(name,uv) SC_COLOR(name,uv).xy
#endif

float3 sc_unpack_normal(float2 slopes)
{
    float2 squares = slopes * slopes;
    float height = sqrt(1 - min(squares.x + squares.y, 1));
    return normalize(float3(slopes, height));
}
#endif

float3 sc_world_normal(float2 uv, float3x3 frame)
{
#if category_bump_mapping
    float3 local = sc_unpack_normal(SC_SLOPE(bump_map, uv));
#if category_bump_mapping == 2
    float3 detail = sc_unpack_normal(SC_SLOPE(bump_detail_map, uv));
#if defined(pc) && !defined(SC_PORT_RETAIL)
    local.xy += detail.xy * SC_P(bump_detail_coefficient).x;
#else
    local.xy += detail.xy;
#endif
    local = normalize(local);
#endif
    return normalize(mul(local, frame));
#else
    return frame[2];
#endif
}
#endif
#endif
