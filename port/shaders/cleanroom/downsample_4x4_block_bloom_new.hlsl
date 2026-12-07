//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"
#ifdef pc
cbuffer DownsamplePS { float4 intensity_vector; };
CR_DECL_SAMPLER_2D(dark_source_sampler, 0);
#else
float4 intensity_vector : register(c3);
sampler2D dark_source_sampler : register(s0);
#endif

float4 bloom_sample(float2 uv)
{
#ifdef pc
    float3 dark = CR_SAMPLE_2D(dark_source_sampler, uv).rgb;
#else
    float3 dark = tex2D(dark_source_sampler, uv).rgb;
#endif
    float3 radiance = (dark * dark + 1e-8f) * CR_DARK_MULT;
    float intensity = dot(radiance, intensity_vector.rgb);
    float bloom = max(intensity * CR_POST_SCALE.y, intensity - CR_POST_SCALE.x);
    return float4(radiance * (bloom / max(intensity, 1e-8f)), intensity);
}

float4 default_ps(CrScreenIn input) : SV_Target
{
    float2 offset = 0.7f * CR_POST_PIXEL_SIZE.xy;
    return 0.25f * (bloom_sample(input.uv - offset) + bloom_sample(input.uv + offset)
        + bloom_sample(input.uv + float2(-offset.x, offset.y))
        + bloom_sample(input.uv + float2(offset.x, -offset.y)));
}
#endif
