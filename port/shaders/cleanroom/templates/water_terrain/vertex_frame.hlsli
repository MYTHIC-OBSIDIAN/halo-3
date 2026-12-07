#ifdef pc
#define WT_CLIP_POSITION SV_Position
cbuffer ViewVS WT_BUFFER(b1)
{
    float4x4 View_Projection, View;
    float4x2 Screen;
    float4 v_clip_plane;
    float vs_total_time;
    float3 vs_total_time_pad;
    bool v_always_true;
};
#define WT_CAMERA View._m03_m13_m23
cbuffer AtmosphereVS WT_BUFFER(b3)
{
    float4 v_atmosphere_constant_0, v_atmosphere_constant_1, v_atmosphere_constant_2;
    float4 v_atmosphere_constant_3, v_atmosphere_constant_4, v_atmosphere_constant_5;
    float4 v_atmosphere_constant_extra;
};
#else
#define WT_CLIP_POSITION POSITION
float4x4 View_Projection : register(c0);
float3 WT_CAMERA : register(c7);
float4 v_atmosphere_constant_extra : register(c15);
float4 v_atmosphere_constant_0 : register(c233);
float4 v_atmosphere_constant_1 : register(c234);
float4 v_atmosphere_constant_2 : register(c235);
float4 v_atmosphere_constant_3 : register(c236);
float4 v_atmosphere_constant_4 : register(c237);
float4 v_atmosphere_constant_5 : register(c238);
#endif

void atmospheric_light(float3 world, out float3 transmission, out float3 scatter)
{
    float limit = v_atmosphere_constant_1.w;
    transmission = 1;
    scatter = 0;
    if (limit < 0) return;

    float3 ray = world - WT_CAMERA;
    float span = length(ray);
    float cosine = dot(ray / span, v_atmosphere_constant_0.xyz);
    span = clamp(span + v_atmosphere_constant_0.w, 0, limit);

    float2 height = max(float2(WT_CAMERA.z, world.z) - v_atmosphere_constant_3.w, 0);
    float2 scale = float2(v_atmosphere_constant_4.w, v_atmosphere_constant_5.w);
    float dh = height.x - height.y;
    float2 density = exp2(-height.x * 1.44269504 / scale);
    if (dh*dh > .001)
        density = (exp2(-height.y * 1.44269504 / scale) - density) * scale / dh;
    float2 path = span * density;
    transmission = exp2(-(path.x * v_atmosphere_constant_3.xyz + path.y * v_atmosphere_constant_2.xyz));

    float3 phase = v_atmosphere_constant_4.xyz * (1+cosine*cosine);
    phase += v_atmosphere_constant_5.xyz * pow(v_atmosphere_constant_2.w-v_atmosphere_constant_extra.x*cosine,-1.5);
    scatter = (1-transmission) * phase * v_atmosphere_constant_1.xyz;
}
