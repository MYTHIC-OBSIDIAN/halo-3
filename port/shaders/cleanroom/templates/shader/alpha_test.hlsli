#ifndef SC_ALPHA_TEST_HLSLI
#define SC_ALPHA_TEST_HLSLI
float sc_coverage(float2 uv)
{
#if SC_ALPHA && category_alpha_test
    float alpha = SC_READ(alpha_test_map, uv).a;
#if SC_CLIP_ALPHA || defined(NO_ALPHA_TO_COVERAGE)
#ifdef SC_PORT_RETAIL
    clip(alpha - 128.0f / 255.0f);
#else
    clip(alpha - 0.5f);
#endif
#endif
    return alpha;
#else
    return 1;
#endif
}
#endif
