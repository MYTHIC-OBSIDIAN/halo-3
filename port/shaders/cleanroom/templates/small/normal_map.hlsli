SAMPLER(2D, bump_map);
PARAM(float4, bump_map_xform);

float3 material_normal(float2 uv, float3x3 basis)
{
    float2 coord = material_uv(uv, bump_map_xform);
#ifdef pc
    float2 xy = TPL_BIASED(bump_map, coord).xy;
#else
    float4 signed_texel;
    asm { tfetch2D signed_texel, coord, bump_map, FetchValidOnly = false };
    float2 xy = signed_texel.xy;
#endif
    float2 square = xy * xy;
    float height = sqrt(1 - min(square.x + square.y, 1));
    return normalize(mul(normalize(float3(xy, height)), basis));
}
