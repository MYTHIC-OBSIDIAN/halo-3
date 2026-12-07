// The definition carries a multiply-map shadow variant even when none of
// the map's material instances select that combination of categories.
#if category_alpha_test
cbuffer MaterialParameters : register(b10)
{
    float4 MP_alpha_test_map_xform;
#if category_alpha_test == 2
    float4 MP_multiply_map_xform;
#endif
};
Texture2D<float4> MT_alpha_test_map : register(t0);
SamplerState MS_alpha_test_map : register(s0);
#if category_alpha_test == 2
Texture2D<float4> MT_multiply_map : register(t1);
SamplerState MS_multiply_map : register(s1);
#endif
#endif

void shadow_generate_ps(float2 uv : TEXCOORD1)
{
#if category_alpha_test
    float2 alphaUV = uv * MP_alpha_test_map_xform.xy + MP_alpha_test_map_xform.zw;
    float coverage = MT_alpha_test_map.Sample(MS_alpha_test_map, alphaUV).a;
#if category_alpha_test == 2
    float2 multiplyUV = uv * MP_multiply_map_xform.xy + MP_multiply_map_xform.zw;
    coverage *= MT_multiply_map.Sample(MS_multiply_map, multiplyUV).a;
#endif
    clip(coverage - 0.5);
#endif
}
