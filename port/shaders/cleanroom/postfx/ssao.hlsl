//@generate screen
//@stages vs ps
#define PF_CUSTOM_VS
#include "postfx.hlsli"

struct OcclusionPixel
{
    float4 position : PF_POSITION;
    float4 uvNoise : TEXCOORD0;
    float3 ray : TEXCOORD1;
};

#ifdef VERTEX_SHADER
#ifdef pc
PF_BUFFER(SSAOVS, 1) { float4 TEXCOORD_SCALE, VS_FRUSTUM_SCALE; };
#else
float4 TEXCOORD_SCALE : register(c240);
float4 VS_FRUSTUM_SCALE : register(c241);
#endif

OcclusionPixel default_vs(QuadVertex vertex)
{
    OcclusionPixel pixel;
    pixel.position = float4(vertex.xy, 0.5, 1);
    float3 centered = float3(vertex.uv, 1) + float3(-0.5, -0.5, 0);
    pixel.ray = centered * float3(VS_FRUSTUM_SCALE.xy, 1);
    pixel.uvNoise.xy = vertex.uv;
    pixel.uvNoise.zw = vertex.uv * TEXCOORD_SCALE.xy;
    return pixel;
}
#endif

#ifdef PIXEL_SHADER
#ifdef pc
PF_BUFFER(SSAOPS, 2)
{
    float4 SSAO_PARAMS, PS_FRUSTUM_SCALE;
    float4 PS_REG_SSAO_MV_1, PS_REG_SSAO_MV_2, PS_REG_SSAO_MV_3;
};
#define AO_UV(uv) pf_view_uv(uv)
#else
float4 SSAO_PARAMS : register(c3);
float4 PS_FRUSTUM_SCALE : register(c4);
float4 PS_REG_SSAO_MV_1 : register(c5);
float4 PS_REG_SSAO_MV_2 : register(c6);
float4 PS_REG_SSAO_MV_3 : register(c7);
#define AO_UV(uv) (uv)
#endif
PF_TEXTURE(depth_sampler, 0);
PF_TEXTURE(normal_sampler, 1);
PF_TEXTURE(noise_sampler, 2);

// The first four probes face the diagonals. The shorter, steeper probes
// cover the gaps between them.
static const half3 probeVector[8] = {
    0.100 * normalize(half3( 1, -1, 0.5)), 0.090 * normalize(half3(-1, -1, 0.5)),
    0.080 * normalize(half3( 1,  1, 0.5)), 0.070 * normalize(half3(-1,  1, 0.5)),
    0.060 * normalize(half3(-1,  0, 1)),   0.050 * normalize(half3( 1,  0, 1)),
    0.045 * normalize(half3( 0, -1, 1)),   0.040 * normalize(half3( 0,  1, 1))
};

half probeDistance(half3 direction, float3 radius, float3 origin)
{
    half3 p = direction * radius + origin;
    float2 uv = (p.xy / p.z) * PS_FRUSTUM_SCALE.zw + 0.5;
    return PF_READ(depth_sampler, AO_UV(uv)).r - p.z;
}

float4 default_ps(OcclusionPixel pixel) : PF_TARGET
{
    float depth = PF_READ(depth_sampler, AO_UV(pixel.uvNoise.xy)).r;
    if (depth > 2000.0)
        return 1.0;

    float3 normal = PF_READ(normal_sampler, AO_UV(pixel.uvNoise.xy)).xyz * 2 - 1;
    float3 viewNormal = float3(dot(normal, PS_REG_SSAO_MV_1.xyz),
                               dot(normal, PS_REG_SSAO_MV_2.xyz),
                               dot(normal, PS_REG_SSAO_MV_3.xyz));
    float4 noise = PF_READ(noise_sampler, pixel.uvNoise.zw);
    half3 oriented[8];
    for (int i = 0; i < 8; ++i)
    {
        half3 direction = probeVector[i];
        half2 xy = float2(dot(direction.xy, noise.xy), dot(direction.xy, noise.zw));
        oriented[i] = reflect(half3(xy, direction.z), normalize(viewNormal + half3(0, 0, -1.0)));
    }

    float3 radius = SSAO_PARAMS.xxx * (1.4 + depth / 10.0h) * saturate(depth * 0.5);
    float3 origin = depth * pixel.ray / pixel.ray.z;
    float rangeScale = SSAO_PARAMS.z / radius.z;
    float slope = 64.0 / radius.z;
    half4 open = 0;
    float total = 0.0;
    for (int group = 0; group < 2; ++group)
    {
        int first = group * 4;
        half4 delta = half4(probeDistance(oriented[first],     radius, origin),
                            probeDistance(oriented[first + 1], radius, origin),
                            probeDistance(oriented[first + 2], radius, origin),
                            probeDistance(oriented[first + 3], radius, origin));
        float4 d = delta * rangeScale;
        float4 confidence = 1 - (saturate(-d) + saturate(abs(d))) * 0.5;
        float4 weight = max(confidence, 0.5);
        open += lerp(1.0, saturate(delta * slope + 1), saturate(confidence * 2)) * weight;
        total += dot(weight, 1.0);
    }

    float access = saturate(dot(open, 1.0 / total));
    float strength = SSAO_PARAMS.w * saturate(2.0 - depth / 1000.0);
    return lerp(1.0, access * access, strength);
}
#endif
