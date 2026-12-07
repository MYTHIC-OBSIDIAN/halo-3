#ifdef pc
FX_VK(FX_ATMOSPHERE_SLOT) cbuffer AtmosphereVS
{
    float4 skyPhase[6];
    float4 skyAsymmetry;
};
#define FX_EYE View._m03_m13_m23
#else
float3 FX_EYE : register(c7);
float4 skyPhase[6] : register(c233);
float4 skyAsymmetry : register(c15);
#endif

// Integrate exponential density along the sightline. Nearly horizontal rays
// use the density at the eye to avoid a division by the height difference.
void fx_aerial(float3 eye, float3 world, out float3 transmission, out float3 haze)
{
    transmission = 1;
    haze = 0;
    if (skyPhase[1].w < 0) return;

    float3 ray = eye - world;
    float span = length(ray);
    float mu = -dot(ray / span, skyPhase[0].xyz);
    span = min(max(0, span + skyPhase[0].w), skyPhase[1].w);
    float2 altitude = max(float2(eye.z, world.z) - skyPhase[3].w, 0);
    float delta = altitude.x - altitude.y;
    altitude *= log2(exp(1.0));
    float2 falloff = float2(skyPhase[4].w, skyPhase[5].w);
    float2 atEye = exp2(-altitude.x / falloff);
    float2 integral;
    if (delta * delta > 0.001)
        integral = -(atEye - exp2(-altitude.y / falloff)) * span * falloff / delta;
    else
        integral = atEye * span;

    transmission = exp2(-(skyPhase[2].xyz * integral.y + skyPhase[3].xyz * integral.x));
    float3 rayleigh = skyPhase[4].xyz * (1 + mu * mu);
    float3 mie = skyPhase[5].xyz * pow(skyPhase[2].w - skyAsymmetry.x * mu, -1.5);
    haze = skyPhase[1].xyz * (rayleigh + mie) * (1 - transmission);
}
