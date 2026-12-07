//@generate screen
//@stages vs ps
#include "postfx.hlsli"

#ifdef PIXEL_SHADER
#ifdef pc
PF_BUFFER(LightshaftsPS, 15)
{
    float4 g_tint, g_sun_pos, g_inner_size;
};
#else
float4 g_tint : register(c2);
float4 g_sun_pos : register(c3);
float4 g_inner_size : register(c4);
#endif
PF_TEXTURE(color_sampler, 0);
PF_TEXTURE(depth_sampler, 1);

float4 default_ps(PF_PIXEL_POSITION pixel : PF_RASTER_SEMANTIC, float2 uv : TEXCOORD0) : PF_TARGET
{
    float3 radiance = PF_VIEW_READ(color_sampler, 0, uv).rgb;
    float z = PF_VIEW_READ(depth_sampler, 1, uv).r;
    float2 fromSun = uv - g_sun_pos.xy;
    float2 inner = fromSun * g_inner_size.xy;
    float2 outer = fromSun * g_sun_pos.zw;
    float rim = pow(saturate(1 - dot(outer, outer)), 2);
    float core = saturate(pow(saturate(dot(inner, inner)), 2));
    float brightness = dot(radiance, float3(0.299, 0.587, 0.114));
    radiance *= saturate((brightness - g_tint.w) * 10);
    radiance *= saturate(z * g_inner_size.z + g_inner_size.w);
    return float4(radiance * rim * core, 0);
}
#endif
